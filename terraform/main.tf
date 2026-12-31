data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# Key policy: account administration through IAM, and CloudWatch Logs may use the key for log groups in this account.
data "aws_iam_policy_document" "platform_key" {
  statement {
    sid       = "AccountAdministration"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid = "CloudWatchLogsEncryption"
    actions = [
      "kms:Encrypt*",
      "kms:Decrypt*",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:Describe*",
    ]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["logs.${data.aws_region.current.name}.amazonaws.com"]
    }

    condition {
      test     = "ArnLike"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:*"]
    }
  }
}

resource "aws_kms_key" "platform" {
  description             = "${var.name_prefix} platform encryption key"
  enable_key_rotation     = true
  deletion_window_in_days = 30
  policy                  = data.aws_iam_policy_document.platform_key.json
}

resource "aws_kms_alias" "platform" {
  name          = "alias/${var.name_prefix}-platform"
  target_key_id = aws_kms_key.platform.key_id
}

resource "aws_secretsmanager_secret" "app_config" {
  name                    = "${var.name_prefix}/app-config"
  description             = "Application configuration. The value is set outside Terraform, never in code."
  kms_key_id              = aws_kms_key.platform.arn
  recovery_window_in_days = var.environment == "prod" ? 30 : 7
}

module "network" {
  source = "./modules/network"

  name_prefix        = var.name_prefix
  vpc_cidr           = var.vpc_cidr
  az_count           = var.az_count
  kms_key_arn        = aws_kms_key.platform.arn
  log_retention_days = var.log_retention_days
}

module "vpc_endpoints" {
  source = "./modules/vpc_endpoints"

  name_prefix            = var.name_prefix
  vpc_id                 = module.network.vpc_id
  vpc_cidr               = var.vpc_cidr
  private_subnet_ids     = module.network.private_subnet_ids
  private_route_table_id = module.network.private_route_table_id
}

module "registry" {
  source = "./modules/registry"

  name_prefix      = var.name_prefix
  kms_key_arn      = aws_kms_key.platform.arn
  keep_image_count = var.keep_image_count
}

module "storage" {
  source = "./modules/storage"

  name_prefix = var.name_prefix
  kms_key_arn = aws_kms_key.platform.arn
}

module "messaging" {
  source = "./modules/messaging"

  name_prefix = var.name_prefix
  kms_key_arn = aws_kms_key.platform.arn
}

module "database" {
  source = "./modules/database"

  name_prefix           = var.name_prefix
  vpc_id                = module.network.vpc_id
  db_subnet_group_name  = module.network.database_subnet_group_name
  kms_key_arn           = aws_kms_key.platform.arn
  instance_class        = var.database_instance_class
  instance_count        = var.database_instance_count
  backup_retention_days = var.backup_retention_days
  deletion_protection   = var.deletion_protection
}

module "identity" {
  source = "./modules/identity"

  name_prefix         = var.name_prefix
  deletion_protection = var.deletion_protection
}

module "edge" {
  source = "./modules/edge"

  name_prefix         = var.name_prefix
  vpc_id              = module.network.vpc_id
  vpc_cidr            = var.vpc_cidr
  public_subnet_ids   = module.network.public_subnet_ids
  container_port      = var.container_port
  certificate_arn     = var.certificate_arn
  kms_key_arn         = aws_kms_key.platform.arn
  log_retention_days  = var.log_retention_days
  deletion_protection = var.deletion_protection
}

# The database accepts PostgreSQL only from the API tasks. Declared here so neither module depends on the other.
resource "aws_vpc_security_group_ingress_rule" "database_from_api" {
  security_group_id            = module.database.security_group_id
  referenced_security_group_id = module.runtime.security_group_id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  description                  = "PostgreSQL from the agent API tasks"
}

module "runtime" {
  source = "./modules/runtime"

  # The listener must exist before the service registers tasks into the target group.
  depends_on = [module.edge]

  name_prefix                = var.name_prefix
  vpc_id                     = module.network.vpc_id
  vpc_cidr                   = var.vpc_cidr
  private_subnet_ids         = module.network.private_subnet_ids
  image_uri                  = "${module.registry.repository_url}:${var.image_tag}"
  kms_key_arn                = aws_kms_key.platform.arn
  secret_arn                 = aws_secretsmanager_secret.app_config.arn
  database_secret_arn        = module.database.master_user_secret_arn
  database_security_group_id = module.database.security_group_id
  bucket_arn                 = module.storage.bucket_arn
  queue_arn                  = module.messaging.queue_arn
  alb_security_group_id      = module.edge.alb_security_group_id
  target_group_arn           = module.edge.target_group_arn
  load_balancer_enabled      = module.edge.https_enabled
  container_port             = var.container_port
  log_retention_days         = var.log_retention_days
  desired_count              = var.desired_count
}

module "observability" {
  source = "./modules/observability"

  name_prefix            = var.name_prefix
  aws_region             = var.aws_region
  alb_arn_suffix         = module.edge.alb_arn_suffix
  waf_metric_name        = "${var.name_prefix}-edge"
  cluster_name           = module.runtime.cluster_name
  service_name           = module.runtime.service_name
  queue_name             = module.messaging.queue_name
  dead_letter_queue_name = module.messaging.dead_letter_queue_name
  db_cluster_id          = module.database.cluster_id
}
