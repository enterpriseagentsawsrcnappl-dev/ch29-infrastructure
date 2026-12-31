# Prod environment. Contains no secrets. image_tag and certificate_arn are passed by the pipeline with -var.
# The CIDR does not overlap with dev (10.40.0.0/16).
aws_region              = "ap-south-1"
environment             = "prod"
name_prefix             = "eaip-prod"
vpc_cidr                = "10.50.0.0/16"
az_count                = 3
desired_count           = 3
keep_image_count        = 30
log_retention_days      = 365
database_instance_class = "db.r6g.large"
database_instance_count = 2
backup_retention_days   = 35
deletion_protection     = true
