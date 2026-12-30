#!/usr/bin/env bash
# Roll the agent API back to a previous immutable image tag.
# It re-plans Terraform with the old tag. The default is a dry run. Pass --apply to apply the saved plan.
#
# usage: scripts/rollback.sh <dev|prod> <previous-image-tag> [--apply]
# needs:  terraform, aws CLI, TF_STATE_BUCKET set, AWS credentials for the environment
set -euo pipefail

usage() {
  echo "usage: $0 <dev|prod> <previous-image-tag> [--apply]" >&2
  exit 2
}

[[ $# -ge 2 && $# -le 3 ]] || usage
ENVIRONMENT="$1"
TAG="$2"
MODE="${3:-}"

case "$ENVIRONMENT" in
  dev|prod) ;;
  *) echo "environment must be dev or prod" >&2; exit 2 ;;
esac

if [[ -n "$MODE" && "$MODE" != "--apply" ]]; then
  usage
fi

if [[ -z "$TAG" || "$TAG" == "latest" ]]; then
  echo "refusing an empty or mutable tag (latest)" >&2
  exit 2
fi

if [[ ! "$TAG" =~ ^[A-Za-z0-9._-]{1,128}$ ]]; then
  echo "image tag contains characters that are not allowed" >&2
  exit 2
fi

: "${TF_STATE_BUCKET:?set TF_STATE_BUCKET to the Terraform state bucket}"
AWS_REGION="${AWS_REGION:-ap-south-1}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/terraform"

terraform init -input=false -reconfigure \
  -backend-config="bucket=$TF_STATE_BUCKET" \
  -backend-config="key=$ENVIRONMENT/terraform.tfstate" \
  -backend-config="region=$AWS_REGION" \
  -backend-config="encrypt=true" \
  -backend-config="use_lockfile=true" >/dev/null

REPO_NAME="$(terraform output -raw ecr_repository_name)"
echo "Checking that $REPO_NAME:$TAG exists in ECR"
aws ecr describe-images --region "$AWS_REGION" \
  --repository-name "$REPO_NAME" --image-ids "imageTag=$TAG" >/dev/null

PLAN="rollback-$ENVIRONMENT.tfplan"
terraform plan -input=false -lock=true \
  -var-file="environments/$ENVIRONMENT.tfvars" \
  -var="image_tag=$TAG" \
  -out="$PLAN"

if [[ "$MODE" == "--apply" ]]; then
  terraform apply -input=false "$PLAN"
  echo "Rolled back $ENVIRONMENT to $TAG. Check health and logs before closing the incident."
else
  echo "Dry run. Plan saved to terraform/$PLAN. Re-run with --apply to roll back."
fi
