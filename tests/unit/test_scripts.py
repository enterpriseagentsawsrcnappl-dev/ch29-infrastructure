"""Checks for the helper scripts. Nothing here calls AWS or runs a real Terraform plan."""

import subprocess

import pytest

from tests.unit.conftest import ROOT

SCRIPTS = ROOT / "scripts"


def _run(script, *args):
    return subprocess.run(
        ["bash", str(SCRIPTS / script), *args], capture_output=True, text=True, timeout=30
    )


@pytest.mark.parametrize("script", ["check_terraform.sh", "rollback.sh"])
def test_scripts_have_strict_mode_and_valid_syntax(script):
    text = (SCRIPTS / script).read_text(encoding="utf-8")
    assert text.startswith("#!/usr/bin/env bash")
    assert "set -euo pipefail" in text
    result = subprocess.run(["bash", "-n", str(SCRIPTS / script)], capture_output=True, text=True)
    assert result.returncode == 0, result.stderr


def test_rollback_without_arguments_prints_usage():
    result = _run("rollback.sh")
    assert result.returncode == 2
    assert "usage:" in result.stderr


def test_rollback_rejects_unknown_environment():
    result = _run("rollback.sh", "qa", "abc123")
    assert result.returncode == 2
    assert "dev or prod" in result.stderr


def test_rollback_refuses_mutable_latest_tag():
    result = _run("rollback.sh", "prod", "latest")
    assert result.returncode == 2
    assert "mutable" in result.stderr


def test_rollback_rejects_unsafe_tag_characters():
    result = _run("rollback.sh", "dev", "abc;rm -rf")
    assert result.returncode == 2


def test_rollback_defaults_to_dry_run_and_never_auto_approves():
    text = (SCRIPTS / "rollback.sh").read_text(encoding="utf-8")
    assert '"--apply"' in text
    assert "-auto-approve" not in text
    assert "Dry run" in text


def test_check_script_runs_init_without_backend_then_validate():
    text = (SCRIPTS / "check_terraform.sh").read_text(encoding="utf-8")
    assert "init -backend=false" in text
    assert "terraform validate" in text
    assert "terraform fmt -check" in text
