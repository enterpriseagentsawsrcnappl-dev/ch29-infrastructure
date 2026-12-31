"""Checks for the AWS modules added for the PRD: each exists, is wired into the root module, and sets encryption,
TLS and least-privilege settings. Static checks only: no AWS credentials, no network."""

import json
import re

import pytest

from tests.unit.conftest import TF_DIR

MODULES = [
    "network", "vpc_endpoints", "registry", "runtime", "edge", "storage",
    "messaging", "database", "identity", "observability",
]


def _module_text(tf_files, name):
    return "\n".join(v for k, v in tf_files.items() if k.startswith(f"terraform/modules/{name}/"))


def _resource_body(text, rtype, name):
    m = re.search(rf'resource\s+"{rtype}"\s+"{name}"\s*\{{', text)
    assert m, f"{rtype}.{name} not found"
    depth, i = 1, m.end()
    while depth and i < len(text):
        depth += {"{": 1, "}": -1}.get(text[i], 0)
        i += 1
    return text[m.end():i - 1]


def _resource_types(text):
    return set(re.findall(r'^resource\s+"([^"]+)"', text, re.M))


@pytest.mark.parametrize("module", MODULES)
def test_each_module_has_main_variables_and_outputs(module):
    for name in ["main.tf", "variables.tf", "outputs.tf"]:
        assert (TF_DIR / "modules" / module / name).is_file(), f"{module}/{name}"


def test_root_module_calls_every_module(tf_files):
    root = tf_files["terraform/main.tf"]
    for module in MODULES:
        assert re.search(rf'module\s+"[^"]+"\s*\{{[^}}]*source\s*=\s*"\./modules/{module}"', root, re.S), module


def test_all_prd_services_are_declared(tf_files):
    types = _resource_types("\n".join(tf_files.values()))
    required = {
        "aws_rds_cluster",              # Aurora PostgreSQL
        "aws_s3_bucket",                # S3
        "aws_sqs_queue",                # SQS
        "aws_cognito_user_pool",        # Cognito
        "aws_lb",                       # ALB
        "aws_wafv2_web_acl",            # AWS WAF
        "aws_wafv2_web_acl_association",
        "aws_vpc_endpoint",             # VPC endpoints
        "aws_flow_log",                 # VPC flow logs
        "aws_cloudwatch_dashboard",     # CloudWatch dashboards
        "aws_ecs_service",
        "aws_secretsmanager_secret",
        "aws_kms_key",
    }
    assert required <= types, required - types


def test_aurora_is_encrypted_with_kms_and_forces_tls(tf_files):
    db = _module_text(tf_files, "database")
    cluster = _resource_body(db, "aws_rds_cluster", "this")
    assert re.search(r"storage_encrypted\s*=\s*true", cluster)
    assert re.search(r"kms_key_id\s*=\s*var\.kms_key_arn", cluster)
    assert re.search(r"manage_master_user_password\s*=\s*true", cluster)
    assert re.search(r'engine\s*=\s*"aurora-postgresql"', cluster)
    assert re.search(r"deletion_protection\s*=\s*var\.deletion_protection", cluster)
    assert re.search(r'name\s*=\s*"rds\.force_ssl"\s*\n\s*value\s*=\s*"1"', db)
    assert re.search(r"publicly_accessible\s*=\s*false", db)
    assert not re.search(r"master_password\s*=", db), "no master password in code"


def test_aurora_has_no_password_or_ingress_rules_inline(tf_files):
    db = _module_text(tf_files, "database")
    sg = _resource_body(db, "aws_security_group", "database")
    assert not re.search(r"\b(ingress|egress)\s*\{", sg)  # rules are added as separate resources


def test_database_port_opens_only_to_the_api_security_group(tf_files):
    root = tf_files["terraform/main.tf"]
    rule = _resource_body(root, "aws_vpc_security_group_ingress_rule", "database_from_api")
    assert "referenced_security_group_id = module.runtime.security_group_id" in rule
    assert "from_port                    = 5432" in rule


def test_s3_bucket_is_encrypted_versioned_and_private(tf_files):
    storage = _module_text(tf_files, "storage")
    assert re.search(r'sse_algorithm\s*=\s*"aws:kms"', storage)
    assert re.search(r"kms_master_key_id\s*=\s*var\.kms_key_arn", storage)
    assert re.search(r'status\s*=\s*"Enabled"', storage)
    pab = _resource_body(storage, "aws_s3_bucket_public_access_block", "artifacts")
    for flag in ["block_public_acls", "block_public_policy", "ignore_public_acls", "restrict_public_buckets"]:
        assert re.search(rf"{flag}\s*=\s*true", pab), flag
    assert re.search(r'object_ownership\s*=\s*"BucketOwnerEnforced"', storage)
    assert "aws:SecureTransport" in storage


def test_every_s3_bucket_has_a_public_access_block(tf_files):
    for module in ["storage", "edge"]:
        text = _module_text(tf_files, module)
        assert len(re.findall(r'resource\s+"aws_s3_bucket"', text)) == len(
            re.findall(r'resource\s+"aws_s3_bucket_public_access_block"', text)
        ), module


def test_alb_log_bucket_uses_sse_s3_because_alb_logs_do_not_support_kms(tf_files):
    edge = _module_text(tf_files, "edge")
    assert re.search(r'sse_algorithm\s*=\s*"AES256"', edge)
    assert "logdelivery.elasticloadbalancing.amazonaws.com" in edge


def test_sqs_queues_are_kms_encrypted_with_a_dead_letter_queue(tf_files):
    msg = _module_text(tf_files, "messaging")
    events = _resource_body(msg, "aws_sqs_queue", "events")
    dlq = _resource_body(msg, "aws_sqs_queue", "dead_letter")
    for body in (events, dlq):
        assert re.search(r"kms_master_key_id\s*=\s*var\.kms_key_arn", body)
        assert re.search(r"sqs_managed_sse_enabled\s*=\s*false", body)
    assert "redrive_policy" in events and "deadLetterTargetArn" in events
    assert msg.count("aws:SecureTransport") >= 1


def test_cognito_pool_enforces_strong_passwords_and_no_self_signup(tf_files):
    ident = _module_text(tf_files, "identity")
    assert re.search(r"allow_admin_create_user_only\s*=\s*true", ident)
    assert re.search(r"minimum_length\s*=\s*(1[2-9]|[2-9]\d)", ident)
    assert re.search(r"require_symbols\s*=\s*true", ident)
    assert re.search(r"software_token_mfa_configuration", ident)
    assert re.search(r"generate_secret\s*=\s*false", ident)
    assert "generate_secret               = true" not in ident


def test_alb_redirects_http_and_uses_tls13_policy(tf_files):
    edge = _module_text(tf_files, "edge")
    http = _resource_body(edge, "aws_lb_listener", "http")
    assert re.search(r'type\s*=\s*"redirect"', http)
    assert re.search(r'protocol\s*=\s*"HTTPS"', http)
    https = _resource_body(edge, "aws_lb_listener", "https")
    assert re.search(r'ssl_policy\s*=\s*"ELBSecurityPolicy-TLS13', https)
    assert re.search(r"count\s*=\s*local\.https_enabled", https)


def test_alb_is_internet_facing_protected_and_logged(tf_files):
    edge = _module_text(tf_files, "edge")
    lb = _resource_body(edge, "aws_lb", "this")
    assert re.search(r"internal\s*=\s*false", lb)
    assert re.search(r"drop_invalid_header_fields\s*=\s*true", lb)
    assert re.search(r"enabled\s*=\s*true", lb)  # access logs
    assert "aws_wafv2_web_acl_association" in edge
    for rule in ["AWSManagedRulesCommonRuleSet", "AWSManagedRulesKnownBadInputsRuleSet", "AWSManagedRulesSQLiRuleSet"]:
        assert rule in edge, rule
    assert "rate_based_statement" in edge
    assert "aws_wafv2_web_acl_logging_configuration" in edge


def test_target_group_health_checks_the_liveness_route(tf_files):
    edge = _module_text(tf_files, "edge")
    assert re.search(r'path\s*=\s*"/health/live"', edge)


def test_vpc_endpoints_cover_the_services_the_tasks_call(tf_files):
    ep = _module_text(tf_files, "vpc_endpoints")
    for service in ["ecr.api", "ecr.dkr", "logs", "secretsmanager", "kms", "sqs", "sts"]:
        assert f'"{service}"' in ep, service
    assert re.search(r'vpc_endpoint_type\s*=\s*"Gateway"', ep)
    assert 'service_name        = "com.amazonaws.${data.aws_region.current.name}.${each.value}"' in ep or re.search(
        r'com\.amazonaws\.\$\{data\.aws_region\.current\.name\}\.\$\{each\.value\}', ep
    )
    assert re.search(r"private_dns_enabled\s*=\s*true", ep)


def test_no_nat_or_internet_route_for_private_subnets(tf_files):
    net = _module_text(tf_files, "network")
    assert "aws_nat_gateway" not in net
    private = _resource_body(net, "aws_route_table", "private")
    assert "0.0.0.0/0" not in private and "route {" not in private


def test_flow_logs_capture_all_traffic_to_an_encrypted_group(tf_files):
    net = _module_text(tf_files, "network")
    flow = _resource_body(net, "aws_flow_log", "this")
    assert re.search(r'traffic_type\s*=\s*"ALL"', flow)
    group = _resource_body(net, "aws_cloudwatch_log_group", "flow_logs")
    assert re.search(r"kms_key_id\s*=\s*var\.kms_key_arn", group)


def test_every_log_group_is_kms_encrypted(tf_files):
    for path, text in tf_files.items():
        for m in re.finditer(r'resource\s+"aws_cloudwatch_log_group"\s+"(\w+)"', text):
            body = _resource_body(text, "aws_cloudwatch_log_group", m.group(1))
            assert "kms_key_id" in body, (path, m.group(1))
            assert "retention_in_days" in body, (path, m.group(1))


def test_platform_key_policy_lets_cloudwatch_logs_use_it(tf_files):
    main = tf_files["terraform/main.tf"]
    assert 'identifiers = ["logs.${data.aws_region.current.name}.amazonaws.com"]' in main
    assert "kms:EncryptionContext:aws:logs:arn" in main


def test_dashboard_covers_the_request_path(tf_files):
    obs = _module_text(tf_files, "observability")
    body = _resource_body(obs, "aws_cloudwatch_dashboard", "platform")
    for namespace in ["AWS/ApplicationELB", "AWS/WAFV2", "AWS/ECS", "AWS/SQS", "AWS/RDS"]:
        assert namespace in body, namespace


def test_task_role_is_scoped_to_one_bucket_queue_and_key(tf_files):
    runtime = tf_files["terraform/modules/runtime/main.tf"]
    policy = _resource_body(runtime, "aws_iam_role_policy", "task_data")
    assert "name   = \"artifacts-events-and-key\"" in policy
    doc = re.search(r'data\s+"aws_iam_policy_document"\s+"task_data"\s*\{(.*?)\n\}', runtime, re.S).group(1)
    assert "var.bucket_arn" in doc and "var.queue_arn" in doc and "var.kms_key_arn" in doc
    assert not re.search(r'resources\s*=\s*\["\*"\]', doc)
    assert not re.search(r'"(s3|sqs|kms):\*"', doc)


@pytest.mark.parametrize("module", MODULES)
def test_no_wildcard_actions_outside_deny_statements(tf_files, module):
    text = _module_text(tf_files, module)
    for m in re.finditer(r'"[a-z0-9]+:\*"|"\*"', text):
        statement_start = text.rfind("statement {", 0, m.start())
        assert statement_start != -1 and 'effect    = "Deny"' in text[statement_start:m.start()], (module, m.group(0))


def test_no_azure_or_bicep_in_new_modules(tf_files):
    for module in MODULES:
        text = _module_text(tf_files, module).lower()
        assert "azure" not in text and "azurerm" not in text, module


def test_dev_and_prod_settings_are_reviewed_differently(tf_files):
    values = {}
    for env in ["dev", "prod"]:
        text = (TF_DIR / "environments" / f"{env}.tfvars").read_text(encoding="utf-8")
        values[env] = dict(re.findall(r"^(\w+)\s*=\s*(\S+)$", text, re.M))
    assert values["prod"]["deletion_protection"] == "true"
    assert values["dev"]["deletion_protection"] == "false"
    assert int(values["prod"]["database_instance_count"]) >= 2
    assert int(values["prod"]["backup_retention_days"]) > int(values["dev"]["backup_retention_days"])


def test_no_secret_values_in_outputs(tf_files):
    outputs = tf_files["terraform/outputs.tf"]
    assert not re.search(r"value\s*=.*password", outputs, re.I)
    assert "master_user_secret_arn" in outputs  # ARN only, never the secret value
