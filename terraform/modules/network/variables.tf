variable "name_prefix" {
  type        = string
  description = "Prefix for resource names and tags."
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for the VPC. Each /16 gives sixteen /20 subnets; see the index plan in main.tf."
}

variable "az_count" {
  type        = number
  description = "Number of availability zones to use."
}

variable "kms_key_arn" {
  type        = string
  description = "KMS key that encrypts the VPC flow log group."
}

variable "log_retention_days" {
  type        = number
  description = "CloudWatch log retention for VPC flow logs, in days."
}
