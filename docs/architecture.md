# Architecture: AWS deployment stack

Terraform defines one environment per variable file (`terraform/environments/dev.tfvars` and `prod.tfvars`).
Both use the same root module, so the two environments differ only in their variables.

```mermaid
flowchart LR
  Eng["Engineer change via pull request"] --> GH["GitHub Actions ci.yml"]
  GH -->|OIDC plan role| S3[("S3 state bucket, encrypted, lockfile")]
  GH -->|OIDC deploy role, saved plan only| AWS

  subgraph AWS["AWS account, one region per environment"]
    KMS["KMS key, rotation on"]
    SM["Secrets Manager secret app-config, no value in code"]
    ECR["ECR repository, IMMUTABLE tags, scan on push"]
    subgraph VPC["VPC, no internet gateway, no NAT"]
      subgraph Priv["Private app subnets, one per zone"]
        ECS["ECS Fargate service agent-api, no public IP"]
      end
      SG["Task security group, no inbound, HTTPS egress in VPC"]
    end
    CW["CloudWatch log group, KMS encrypted, retention"]
    AL["CloudWatch alarm CPU above 80 percent"]
    EXEC["Execution role, pull image and read one secret"]
    TASK["Task role, no policies"]
  end

  KMS --> SM
  KMS --> ECR
  KMS --> CW
  ECR -->|pull by immutable tag| ECS
  SM -->|injected at start| ECS
  EXEC --> ECS
  TASK --> ECS
  SG --> ECS
  ECS --> CW
  CW --> AL
```

## Module responsibilities

| Module | Creates | Security default |
| --- | --- | --- |
| `modules/network` | VPC, one private subnet per zone, route table with no default route, emptied default security group | No inbound or outbound on the default group |
| `modules/registry` | ECR repository, lifecycle policy | Immutable tags, scan on push, KMS encryption |
| `modules/runtime` | ECS cluster, Fargate task and service, task security group, IAM roles, log group, alarm | No public IP, read-only root filesystem, non-root user, deployment rollback on failed health |
| root `main.tf` | KMS key and alias, Secrets Manager secret (empty) | Key rotation, 7 days (dev) or 30 days (prod) secret recovery |

## Not yet in the scaffold

The PRD lists Aurora PostgreSQL, ElastiCache, S3, SQS and EventBridge, Cognito, an ALB with WAF, and flow logs.
These are not implemented here. Add them as separate modules, each with its own tests. VPC endpoints are needed before
the private tasks can reach AWS APIs, because the route table has no internet path.
