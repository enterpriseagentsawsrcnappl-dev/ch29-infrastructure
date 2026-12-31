# ch29-infrastructure: Agent deployment, CI/CD and infrastructure as code

Chapter 29 of Volume 7. This project is infrastructure as code for the agent platform, not a Python API. It contains:

- `terraform/`: an AWS stack with separate `environments/dev.tfvars` and `environments/prod.tfvars`. It covers the VPC
  (public, private and database subnets, flow logs), VPC endpoints, ECR, ECS Fargate behind an ALB with AWS WAF, Aurora
  PostgreSQL, S3, SQS, Cognito, Secrets Manager, KMS and CloudWatch dashboards. Each area is a module under `terraform/modules/`.
- `.github/workflows/ci.yml`: validate, unit tests, Trivy scans that block on CRITICAL findings, saved plans, staged
  deploy to dev, then prod behind a `production` environment with required reviewers. The file is shown for review; it is not run from here.
- `scripts/check_terraform.sh`: format check, `init -backend=false`, validate.
- `scripts/rollback.sh`: roll back to a previous immutable image tag. Dry run by default.
- `tests/unit/`: pytest checks that parse the Terraform and workflow files.
- `docs/`: architecture and request-flow diagrams (Mermaid), and a deploy and rollback runbook.

PRD: [PRD-CH29-INFRASTRUCTURE.md](../../../PRDs/PRD-CH29-INFRASTRUCTURE.md)

## Scope decisions

- **No Azure.** `CONVENTIONS.md` forbids Azure resources in these projects, so this project has no Bicep and no Azure
  resource types. The monorepo's `azure/` Bicep reference (`prd-repos/ch29-infrastructure/azure`) is a separate,
  labelled deliverable and is not copied here. PRD requirement 5 is met by that separate deliverable.
- **No Docker Compose.** There is no application container and no database to run locally, so `docker-compose.yml` is not included.
- **One public door.** The ALB is the only internet-facing resource. It sits behind WAF and redirects HTTP to HTTPS. The
  API tasks accept traffic only from the ALB security group, and the database accepts only from the API tasks.
- **No NAT.** Private subnets have no internet route. Tasks reach AWS through VPC endpoints (S3 gateway; ECR, logs, Secrets
  Manager, KMS, SQS and STS interface endpoints).
- **No Python app layout.** There is no `app/`, `main.py` or FastAPI service, so the conventions' app layout and coverage target do not apply.
  The Python files are tests only.
- **Synthetic values only.** CIDRs, names and tags are examples. The account, state bucket and role ARNs are set in GitHub, never in code.

## Requirements coverage

| PRD requirement | Where it lives |
| --- | --- |
| FR1 AWS environment in Terraform with dev and prod variables | `terraform/main.tf`, `terraform/modules/*`, `terraform/environments/{dev,prod}.tfvars` |
| FR2 format, validation and tests on every change | `ci.yml` jobs `validate` and `test`, `scripts/check_terraform.sh` |
| FR3 scan images, block on critical | `ci.yml` jobs `scan-image` and `scan-config` (Trivy, `exit-code: 1`, `severity: CRITICAL`) |
| FR4 staged deploy, manual approval before prod | `ci.yml` jobs `deploy-dev` then `plan-prod` then `deploy-prod` (`environment: production`) |
| FR5 Azure Bicep kept separate | Not included here (see Scope decisions) |
| PRD section 4 services | Aurora (`modules/database`), S3 (`modules/storage`), SQS (`modules/messaging`), Cognito (`modules/identity`), ALB and WAF (`modules/edge`), VPC endpoints (`modules/vpc_endpoints`), flow logs (`modules/network`), CloudWatch dashboards (`modules/observability`) |

## Acceptance criteria

| Criterion | Status |
| --- | --- |
| Terraform plan for dev and prod has no unreviewed changes at release | Pipeline shape is tested (`test_stages_run_in_order_dev_then_prod`, `test_deploy_jobs_apply_only_the_saved_reviewed_plan`). The plan review itself is a human step, not tested. **Not exercised** against an account. |
| A build with a critical image finding does not deploy | Tested that the scan step fails the job and that deploys depend on it (`test_image_scan_blocks_critical_findings`, `test_validation_tests_and_scans_run_before_any_plan`). **Not exercised**: no image, no ECR, no Trivy run. |
| A rollback restores the previous image version in a test environment | `scripts/rollback.sh` argument checks are tested. The rollback itself **not exercised**: no AWS account. |
| No Azure resource appears in the AWS stack | `test_no_azure_resources_in_the_aws_stack`, `test_no_bicep_or_azure_folder_in_project` |

## Layout

```
ch29-infrastructure/
  .github/workflows/ci.yml
  terraform/
    versions.tf providers.tf variables.tf main.tf outputs.tf
    .terraform.lock.hcl
    environments/dev.tfvars  environments/prod.tfvars
    modules/network  modules/vpc_endpoints  modules/registry  modules/runtime
    modules/edge  modules/storage  modules/messaging  modules/database
    modules/identity  modules/observability
  scripts/check_terraform.sh  scripts/rollback.sh
  tests/unit/conftest.py  test_terraform.py  test_modules.py  test_workflow.py  test_scripts.py
  docs/architecture.md  docs/request-flow.md  docs/runbook.md
  pytest.ini  requirements-test.txt  .gitignore
```

## Run

Unit tests (no AWS credentials, no network, no Docker):

```bash
python -m pip install -r requirements-test.txt
python -m pytest -q -p no:cacheprovider tests/unit
```

Terraform format and validate (needs Terraform 1.6 or later; `init -backend=false` downloads the AWS provider once):

```bash
bash scripts/check_terraform.sh
```

Plan for an environment (needs AWS credentials and a state bucket; not run here):

```bash
cd terraform
terraform init -backend-config="bucket=<state-bucket>" -backend-config="key=dev/terraform.tfstate" \
  -backend-config="region=ap-south-1" -backend-config="encrypt=true" -backend-config="use_lockfile=true"
terraform plan -var-file=environments/dev.tfvars -var="image_tag=<git-sha>"
```

Image tags are immutable and must not be `latest`. Variables are validated in `variables.tf`.

## Endpoints, MCP tools, ports

None. This project has no HTTP API, MCP server or port. Its interfaces are the workflow file, the Terraform variables and the two scripts.

## Test results (measured)

- Unit tests: **85 collected, 85 passed**, run with the local Python 3.12 venv (`pytest 8.4.1`).
- Coverage: not applicable. There is no `app/` package. The tests are static checks on the IaC files, so line coverage of
  Terraform is not measured.
- `terraform fmt -check -recursive`: passed.
- `terraform init -backend=false` and `terraform validate`: passed, with Terraform 1.17.3 installed locally (AWS provider 5.100.0, locked). The pipeline pins Terraform 1.9.8, which was not tested here.
- `docker compose`: not needed for this project.

## Not exercised

- Any `terraform plan` or `apply` against AWS. No account, no credentials, no state bucket.
- The Trivy scans (config and image) and the ECR image scan. No image is built in this repository.
- The GitHub Actions run, the OIDC roles and the `production` approval gate. The workflow is validated as a file only.
- The rollback against a live environment.
- Still not done from the PRD: ElastiCache and EventBridge. Neither is in the stack.
- Not checked for real: the CloudWatch dashboard renders, the Cognito and WAF rules take effect, and the Aurora failover. These need an account.
- The ALB has no HTTPS listener until `certificate_arn` is set. Until then the service has no route in, by design.
- Aurora engine version `16.6` and the instance classes are not checked against the region's availability.
- The production-readiness claim is not made here.

## Check My Understanding

1. **Why are dev and prod separate variable files on one root module, not two copies of the code?**
   One module means both environments run the same resource definitions, so a change is reviewed once and promoted. The variables set only what differs: region, CIDR, desired count, log retention. The prod CIDR (10.50.0.0/16) must not overlap dev (10.40.0.0/16), which a test checks.

2. **What stops a critical container image from reaching production in this pipeline?**
   The `scan-image` job runs Trivy with `severity: CRITICAL` and `exit-code: "1"`. Both deploy stages depend on it through `needs`, so a failing scan stops the run before any plan. If `APP_IMAGE_REPO` is missing, the scan fails too, so the pipeline fails closed.

3. **Why does `deploy-dev` apply `tfplan` instead of running `terraform apply` on the current code?**
   The saved plan is the change that was reviewed. Applying the file means the apply cannot include anything that changed after the plan. The test `test_deploy_jobs_apply_only_the_saved_reviewed_plan` checks that the apply uses `tfplan` and never `-auto-approve`.

4. **Why is `image_tag` not in the tfvars files?**
   It is the commit SHA, which changes on each build. Keeping it out of the files means a plan always names the image being released, and the validation rejects `latest`. The test allows this one variable to be absent from the var files (`PIPELINE_VARIABLES`).

5. **Can the API be reached from the internet?**
   Only through the load balancer, which sits behind WAF and redirects HTTP to HTTPS. The task security group accepts traffic from the load balancer's security group on the API port, not from `0.0.0.0/0`. The test `test_public_ingress_exists_only_on_the_load_balancer` enforces this.

6. **Why can the rollback script not run `terraform apply` on its own?**
   It plans first and only applies with `--apply`. It also checks that the old tag exists in ECR, because an unknown tag would fail at task start. The default is a dry run so a rollback is always a deliberate second command.

7. **What can the task role do?**
   Only what the API needs: read and write objects in one bucket, send and receive on one queue, and use the platform KMS key. The execution role is separate and reads two secrets (app config and the database credentials). Keeping the two roles apart limits what a compromised container can do.

8. **What does the GitHub `production` environment setting add that the YAML cannot?**
   The YAML sets `environment: production`, but GitHub enforces the required reviewers, which are set in repository settings. The job does not start until someone approves it. The file cannot enforce this alone, which is why `docs/runbook.md` lists it as a setup step.
