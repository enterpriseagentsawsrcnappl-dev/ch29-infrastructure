#!/usr/bin/env bash
# Format check, init without a backend, and validate. Used by the pipeline and for local checks.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if ! command -v terraform >/dev/null 2>&1; then
  echo "terraform is not installed. Install Terraform >= 1.6 and re-run." >&2
  exit 127
fi

cd "$ROOT/terraform"
terraform fmt -check -recursive
terraform init -backend=false -input=false >/dev/null
terraform validate
echo "Terraform format and validate passed."
