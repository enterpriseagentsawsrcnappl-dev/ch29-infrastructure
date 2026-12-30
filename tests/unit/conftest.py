import re
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
TF_DIR = ROOT / "terraform"
WORKFLOW = ROOT / ".github" / "workflows" / "ci.yml"


def _read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def tf_text_by_file() -> dict[str, str]:
    """All Terraform source under terraform/, excluding the local .terraform cache."""
    return {
        str(p.relative_to(ROOT)): _read(p)
        for p in sorted(TF_DIR.rglob("*.tf"))
        if ".terraform" not in p.parts
    }


def block_bodies(text: str, kind: str) -> dict[str, str]:
    """Map name -> body for top-level blocks such as: variable "name" { ... }."""
    out: dict[str, str] = {}
    for m in re.finditer(rf'^{kind}\s+"([^"]+)"\s*\{{', text, re.M):
        depth, i = 1, m.end()
        while depth and i < len(text):
            if text[i] == "{":
                depth += 1
            elif text[i] == "}":
                depth -= 1
            i += 1
        out[m.group(1)] = text[m.end() : i - 1]
    return out


@pytest.fixture(scope="session")
def root() -> Path:
    return ROOT


@pytest.fixture(scope="session")
def tf_files() -> dict[str, str]:
    return tf_text_by_file()


@pytest.fixture(scope="session")
def workflow_text() -> str:
    return _read(WORKFLOW)


@pytest.fixture(scope="session")
def workflow() -> dict:
    import yaml

    return yaml.safe_load(_read(WORKFLOW))
