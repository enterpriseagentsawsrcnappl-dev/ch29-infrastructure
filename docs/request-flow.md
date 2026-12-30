# Request and deployment flow

## Deployment flow (pipeline stages)

```mermaid
sequenceDiagram
  participant Dev as "Engineer"
  participant GH as "GitHub Actions"
  participant TF as "Terraform"
  participant ECR as "ECR"
  participant Appr as "Release approver"
  Dev->>GH: push or pull request
  GH->>GH: validate (fmt, init without backend, validate)
  GH->>GH: test (pytest, no cloud credentials)
  GH->>GH: scan config (Trivy, blocks on CRITICAL)
  GH->>ECR: scan image by commit SHA (blocks on CRITICAL, fails if missing)
  GH->>TF: plan dev with image_tag = SHA, save plan
  GH->>TF: apply saved dev plan (main branch only)
  GH->>TF: plan prod with image_tag = SHA, save plan
  GH->>Appr: wait for approval on production environment
  Appr-->>GH: approve
  GH->>TF: apply saved prod plan
```

## Runtime request path (agent API)

```mermaid
sequenceDiagram
  participant Client as "Internal client"
  participant ECS as "ECS task agent-api"
  participant SM as "Secrets Manager"
  participant CW as "CloudWatch Logs"
  Note over ECS,SM: At start, the execution role reads the secret and injects it as APP_CONFIG
  ECS->>SM: GetSecretValue (execution role, one secret only)
  SM-->>ECS: configuration value (KMS decrypt)
  Client->>ECS: request on the private network (no ingress rule, so only allowed clients reach it)
  ECS->>CW: structured logs via awslogs driver
  ECS-->>Client: response
```

The request path has no ingress rule in this scaffold. A load balancer and its security group are added in a later phase.
