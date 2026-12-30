resource "aws_kms_key" "platform" {
  description             = "${var.name_prefix} platform encryption key"
  enable_key_rotation     = true
  deletion_window_in_days = 30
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

  name_prefix = var.name_prefix
  vpc_cidr    = var.vpc_cidr
  az_count    = var.az_count
}

module "registry" {
  source = "./modules/registry"

  name_prefix      = var.name_prefix
  kms_key_arn      = aws_kms_key.platform.arn
  keep_image_count = var.keep_image_count
}

module "runtime" {
  source = "./modules/runtime"

  name_prefix        = var.name_prefix
  vpc_id             = module.network.vpc_id
  vpc_cidr           = var.vpc_cidr
  private_subnet_ids = module.network.private_subnet_ids
  image_uri          = "${module.registry.repository_url}:${var.image_tag}"
  kms_key_arn        = aws_kms_key.platform.arn
  secret_arn         = aws_secretsmanager_secret.app_config.arn
  log_retention_days = var.log_retention_days
  desired_count      = var.desired_count
}
