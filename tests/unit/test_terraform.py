"""Static checks on the AWS Terraform stack. No AWS credentials and no network are needed."""

import ipaddress
import re
import shutil
import subprocess

import pytest

from tests.unit.conftest import ROOT, TF_DIR, block_bodies

PIPELINE_VARIABLES = {"image_tag"}  # set by the pipeline with -var, so no tfvars file needs it
ENV_FILES = {"dev": TF_DIR / "environments" / "dev.tfvars", "prod": TF_DIR / "environments" / "prod.tfvars"}


def _all_tf(tf_files):
    return "\n".join(tf_files.values())


def _resource_types(text):
    return re.findall(r'^(?:resource|data|provider)\s+"([^"]+)"', text, re.M)


def test_root_module_files_exist():
    for name in ["versions.tf", "providers.tf", "variables.tf", "main.tf", "outputs.tf"]:
        assert (TF_DIR / name).is_file(), name


def test_aws_provider_is_declared_and_pinned(tf_files):
    versions = tf_files["terraform/versions.tf"]
    assert "required_providers" in versions
    assert re.search(r'source\s*=\s*"hashicorp/aws"', versions)
    assert re.search(r'version\s*=\s*"~>\s*5\.\d+"', versions)
    assert re.search(r'required_version\s*=\s*"[^"]*1\.\d+', versions)


def test_no_azure_resources_in_the_aws_stack(tf_files):
    for path, text in tf_files.items():
        for kind in _resource_types(text):
            assert not kind.startswith(("azurerm_", "azapi_", "azuread_")), (path, kind)
        assert "azurerm" not in text.lower(), path
        assert "azure" not in text.lower(), path


def test_no_bicep_or_azure_folder_in_project(root):
    assert list(root.rglob("*.bicep")) == []
    assert not (root / "azure").exists()


def test_dev_and_prod_var_files_exist_and_name_their_environment():
    for env, path in ENV_FILES.items():
        assert path.is_file(), path
        text = path.read_text(encoding="utf-8")
        assert re.search(rf'^environment\s*=\s*"{env}"', text, re.M), env


def test_dev_and_prod_networks_do_not_overlap():
    cidrs = {}
    for env, path in ENV_FILES.items():
        m = re.search(r'^vpc_cidr\s*=\s*"([^"]+)"', path.read_text(encoding="utf-8"), re.M)
        assert m, env
        cidrs[env] = ipaddress.ip_network(m.group(1))
    assert not cidrs["dev"].overlaps(cidrs["prod"])


def test_var_files_set_every_required_variable_and_no_unknown_ones(tf_files):
    declared = block_bodies(tf_files["terraform/variables.tf"], "variable")
    required = {n for n, body in declared.items() if not re.search(r"^\s*default\s*=", body, re.M)}
    for env, path in ENV_FILES.items():
        keys = set(re.findall(r"^(\w+)\s*=", path.read_text(encoding="utf-8"), re.M))
        assert (required - PIPELINE_VARIABLES) <= keys, (env, (required - PIPELINE_VARIABLES) - keys)
        assert keys <= set(declared), (env, keys - set(declared))


def test_image_tag_rejects_mutable_latest_tag(tf_files):
    body = block_bodies(tf_files["terraform/variables.tf"], "variable")["image_tag"]
    assert 'var.image_tag != "latest"' in body


def test_ecr_repository_is_immutable_and_scans_on_push(tf_files):
    text = tf_files["terraform/modules/registry/main.tf"]
    assert 'image_tag_mutability = "IMMUTABLE"' in text
    assert re.search(r"scan_on_push\s*=\s*true", text)
    assert re.search(r'encryption_type\s*=\s*"KMS"', text)


def test_default_security_group_has_no_rules(tf_files):
    text = tf_files["terraform/modules/network/main.tf"]
    m = re.search(r'resource\s+"aws_default_security_group"\s+"this"\s*\{([^}]*)\}', text)
    assert m, "default security group must be managed so its rules are removed"
    assert not re.search(r"\b(ingress|egress)\s*\{", m.group(1))


def test_public_ingress_exists_only_on_the_load_balancer(tf_files):
    # The ALB is the single public front door, behind WAF. Every other security group is private.
    assert "::/0" not in _all_tf(tf_files)
    # The only other 0.0.0.0/0 is the public subnet's default route to the internet gateway (a route, not a rule).
    for path, text in tf_files.items():
        if "0.0.0.0/0" in text:
            assert path in ("terraform/modules/edge/main.tf", "terraform/modules/network/main.tf"), path
    net = tf_files["terraform/modules/network/main.tf"]
    assert re.search(r'route\s*\{\s*cidr_block\s*=\s*"0\.0\.0\.0/0"\s*gateway_id', net)
    edge = tf_files["terraform/modules/edge/main.tf"]
    public_ports = set(re.findall(r'from_port\s*=\s*(\d+)\s*\n[^}]*cidr_blocks\s*=\s*\["0\.0\.0\.0/0"\]', edge))
    assert public_ports == {"443", "80"}


def test_api_tasks_accept_traffic_only_from_the_load_balancer(tf_files):
    runtime = tf_files["terraform/modules/runtime/main.tf"]
    ingress = re.findall(r"ingress\s*\{(.*?)\n  \}", runtime, re.S)
    assert len(ingress) == 1
    assert "security_groups = [var.alb_security_group_id]" in ingress[0]
    assert "cidr_blocks" not in ingress[0]
    assert re.search(r"assign_public_ip\s*=\s*false", runtime)
    assert re.search(r"map_public_ip_on_launch\s*=\s*false", tf_files["terraform/modules/network/main.tf"])


def test_task_container_is_hardened(tf_files):
    text = tf_files["terraform/modules/runtime/main.tf"]
    assert re.search(r"readonlyRootFilesystem\s*=\s*true", text)
    assert re.search(r'user\s*=\s*"10001"', text)
    assert "privileged" not in text


def test_task_image_is_pinned_to_the_deploy_tag(tf_files):
    text = tf_files["terraform/main.tf"]
    assert re.search(r'image_uri\s*=\s*"\$\{module\.registry\.repository_url\}:\$\{var\.image_tag\}"', text)


def test_execution_role_reads_only_the_app_and_database_secrets(tf_files):
    text = tf_files["terraform/modules/runtime/main.tf"]
    assert "secretsmanager:GetSecretValue" in text
    assert re.search(r"resources\s*=\s*\[var\.secret_arn, var\.database_secret_arn\]", text)
    assert re.search(r"task_role_arn\s*=\s*aws_iam_role\.task\.arn", text)
    assert not re.search(r'aws_iam_role_policy_attachment"\s+"task"', text)  # no managed policies on the task role


def test_secret_container_is_created_but_no_value_is_stored(tf_files):
    text = _all_tf(tf_files)
    assert 'resource "aws_secretsmanager_secret" "app_config"' in text
    assert "aws_secretsmanager_secret_version" not in text


def test_logs_and_secret_are_encrypted_with_kms(tf_files):
    main = tf_files["terraform/main.tf"]
    runtime = tf_files["terraform/modules/runtime/main.tf"]
    assert re.search(r"kms_key_id\s*=\s*aws_kms_key\.platform\.arn", main)
    assert "kms_key_id        = var.kms_key_arn" in runtime
    assert re.search(r"enable_key_rotation\s*=\s*true", main)


def test_deployment_rolls_back_on_failure(tf_files):
    text = tf_files["terraform/modules/runtime/main.tf"]
    assert re.search(r"rollback\s*=\s*true", text)


def test_no_hardcoded_credentials_or_state_files(root, tf_files):
    patterns = [
        r"AKIA[0-9A-Z]{16}",
        r"ASIA[0-9A-Z]{16}",
        r"ghp_[A-Za-z0-9]{20,}",
        r"github_pat_[A-Za-z0-9_]{20,}",
        r"-----BEGIN [A-Z ]*PRIVATE KEY-----",
        # Long quoted values only. Duration units such as "minutes" are not secrets.
        r'(?i)(password|passwd|token|api_key|secret_key)\s*[=:]\s*"(?!minutes|hours|days|seconds)[^"]{6,}"',
    ]
    texts = list(tf_files.values())
    texts += [p.read_text(encoding="utf-8") for p in ENV_FILES.values()]
    texts += [p.read_text(encoding="utf-8") for p in (root / ".github").rglob("*.yml")]
    texts += [p.read_text(encoding="utf-8") for p in (root / "scripts").glob("*.sh")]
    for pattern in patterns:
        for text in texts:
            assert not re.search(pattern, text), pattern
    state = [p for p in root.rglob("*") if p.is_file() and ".terraform" not in p.parts
             and re.search(r"\.tfstate|\.tfplan$", p.name)]
    assert state == []


@pytest.mark.skipif(shutil.which("terraform") is None, reason="terraform CLI not installed")
def test_terraform_fmt_check_passes():
    result = subprocess.run(
        ["terraform", "fmt", "-check", "-recursive"], cwd=TF_DIR, capture_output=True, text=True
    )
    assert result.returncode == 0, result.stdout + result.stderr
