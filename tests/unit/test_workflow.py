"""Static checks on the CI/CD workflow. The file is validated, never run, by these tests."""

import re


REQUIRED_JOBS = {
    "validate", "test", "scan-config", "scan-image",
    "plan-dev", "deploy-dev", "plan-prod", "deploy-prod",
}


def _trigger(workflow):
    # PyYAML reads the bare key "on" as the boolean True.
    return workflow.get("on", workflow.get(True))


def _needs(job):
    needs = job.get("needs", [])
    return set([needs] if isinstance(needs, str) else needs)


def _steps_text(job):
    return "\n".join(str(step.get("run", "")) + str(step.get("with", "")) for step in job.get("steps", []))


def test_workflow_triggers_and_least_privilege_defaults(workflow):
    trigger = _trigger(workflow)
    assert {"push", "pull_request", "workflow_dispatch"} <= set(trigger)
    assert workflow["permissions"] == {"contents": "read"}


def test_all_required_jobs_exist(workflow):
    assert REQUIRED_JOBS <= set(workflow["jobs"])


def test_validation_tests_and_scans_run_before_any_plan(workflow):
    jobs = workflow["jobs"]
    assert {"validate", "test"} <= _needs(jobs["scan-config"])
    assert {"validate", "test"} <= _needs(jobs["scan-image"])
    assert {"scan-config", "scan-image"} <= _needs(jobs["plan-dev"])


def test_stages_run_in_order_dev_then_prod(workflow):
    jobs = workflow["jobs"]
    assert _needs(jobs["deploy-dev"]) == {"plan-dev"}
    assert _needs(jobs["plan-prod"]) == {"deploy-dev"}
    assert _needs(jobs["deploy-prod"]) == {"plan-prod"}


def test_production_deploy_waits_for_manual_approval(workflow):
    env = workflow["jobs"]["deploy-prod"]["environment"]
    name = env["name"] if isinstance(env, dict) else env
    assert name == "production"
    assert workflow["jobs"]["deploy-dev"]["environment"] in ("dev", {"name": "dev"})


def test_image_scan_blocks_critical_findings(workflow):
    steps = workflow["jobs"]["scan-image"]["steps"]
    trivy = [s for s in steps if str(s.get("uses", "")).startswith("aquasecurity/trivy-action")]
    assert trivy, "no trivy image scan"
    for step in trivy:
        assert str(step["with"]["exit-code"]) == "1"
        assert "CRITICAL" in str(step["with"]["severity"])


def test_config_scan_blocks_critical_findings(workflow):
    steps = workflow["jobs"]["scan-config"]["steps"]
    trivy = [s for s in steps if str(s.get("uses", "")).startswith("aquasecurity/trivy-action")]
    assert trivy and all(str(s["with"]["exit-code"]) == "1" for s in trivy)


def test_deploy_jobs_apply_only_the_saved_reviewed_plan(workflow):
    for name in ("deploy-dev", "deploy-prod"):
        text = _steps_text(workflow["jobs"][name])
        assert "terraform apply -input=false tfplan" in text, name
        assert "-auto-approve" not in text, name
        assert "download-artifact" in str(workflow["jobs"][name]["steps"]), name


def test_plans_are_saved_as_artifacts(workflow):
    for name in ("plan-dev", "plan-prod"):
        text = str(workflow["jobs"][name]["steps"])
        assert "upload-artifact" in text and "tfplan" in text, name


def test_aws_access_uses_oidc_roles_not_static_keys(workflow_text):
    assert "AWS_ACCESS_KEY_ID" not in workflow_text
    assert "AWS_SECRET_ACCESS_KEY" not in workflow_text
    assert "secrets.AWS_PLAN_ROLE_ARN" in workflow_text
    assert "secrets.AWS_DEPLOY_ROLE_ARN" in workflow_text


def test_every_job_has_a_timeout(workflow):
    for name, job in workflow["jobs"].items():
        assert isinstance(job.get("timeout-minutes"), int), name


def test_every_action_is_pinned_to_a_version(workflow):
    for name, job in workflow["jobs"].items():
        for step in job.get("steps", []):
            uses = step.get("uses")
            if uses:
                assert "@" in uses and not re.search(r"@(main|master|latest)$", uses), (name, uses)


def test_no_azure_actions_or_commands(workflow_text):
    assert "azure" not in workflow_text.lower()
    assert "az " not in workflow_text


def test_no_pull_request_target_trigger(workflow_text):
    assert "pull_request_target" not in workflow_text
