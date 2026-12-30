# Runbook: deploy, approve, roll back

This runbook is for the pipeline in `.github/workflows/ci.yml`. It has not been run against a live account.

## Before the first deploy (one time per account)

1. Create the Terraform state bucket with encryption, versioning and public access blocked. Store its name as the repository variable `TF_STATE_BUCKET`.
2. Create two IAM roles that trust the GitHub OIDC provider for this repository only:
   - plan role: read-only, plus ECR pull for the image scan;
   - deploy role: the permissions Terraform needs for this stack.
   Store their ARNs as the secrets `AWS_PLAN_ROLE_ARN` and `AWS_DEPLOY_ROLE_ARN`. These are role ARNs, not keys.
3. Set the repository variable `APP_IMAGE_REPO` to the ECR repository URL (from `terraform output ecr_repository_url`, after the first apply).
4. In GitHub, set the `production` environment to require reviewers. This is the manual approval gate.

## Release

1. Merge to `main`. The pipeline runs validate, test and both scans.
2. The `plan-dev` artifact (`plan.txt`) is the reviewed change. `deploy-dev` applies the saved plan.
3. `plan-prod` runs after dev is applied and uploads `plan.txt`. Read it before approving.
4. Approve the `production` environment. `deploy-prod` applies that saved plan only.

A plan that shows unexpected deletions or changes to IAM, KMS or the network must be rejected, not approved.

## Blocked deploy

- Critical configuration finding: fix the Terraform, re-run.
- Critical image finding: rebuild the image with patched base layers, push a new SHA, re-run. Do not add an ignore entry to get past the scan without a recorded risk acceptance.
- Missing `APP_IMAGE_REPO`: the image scan fails. This is intentional.

## Roll back

```bash
export TF_STATE_BUCKET=<bucket>
scripts/rollback.sh dev <previous-sha>          # dry run: checks the tag exists, saves a plan
scripts/rollback.sh dev <previous-sha> --apply  # applies the saved plan
```

The script refuses `latest` and empty tags, and checks that the tag exists in ECR before it plans. After a rollback, check
the ECS service's running task definition, then the CloudWatch logs and alarm state. Record the incident and the tag used.
