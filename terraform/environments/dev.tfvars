# Dev environment. Contains no secrets. image_tag and certificate_arn are passed by the pipeline with -var.
aws_region              = "ap-south-1"
environment             = "dev"
name_prefix             = "eaip-dev"
vpc_cidr                = "10.40.0.0/16"
az_count                = 2
desired_count           = 1
keep_image_count        = 10
log_retention_days      = 14
database_instance_class = "db.t4g.medium"
database_instance_count = 1
backup_retention_days   = 7
deletion_protection     = false
