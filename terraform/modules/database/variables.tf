variable "name_prefix" {
  type        = string
  description = "Prefix for resource names."
}

variable "vpc_id" {
  type        = string
  description = "VPC for the database security group."
}

variable "db_subnet_group_name" {
  type        = string
  description = "DB subnet group in the database subnets (no internet route)."
}

variable "kms_key_arn" {
  type        = string
  description = "KMS key for storage, backups, Performance Insights and the managed master secret."
}

variable "engine_version" {
  type        = string
  description = "Aurora PostgreSQL engine version."
  default     = "16.6"
}

variable "database_name" {
  type        = string
  description = "Initial database name."
  default     = "agents"
}

variable "master_username" {
  type        = string
  description = "Master user name. The password is generated and stored by RDS in Secrets Manager."
  default     = "agent_admin"
}

variable "instance_class" {
  type        = string
  description = "Instance class for each Aurora instance."
}

variable "instance_count" {
  type        = number
  description = "Number of Aurora instances. Two or more in prod so a failover has a standby."

  validation {
    condition     = var.instance_count >= 1
    error_message = "instance_count must be at least 1."
  }
}

variable "backup_retention_days" {
  type        = number
  description = "Automated backup retention in days."

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "backup_retention_days must be between 1 and 35."
  }
}

variable "deletion_protection" {
  type        = bool
  description = "Block deletion of the cluster."
}
