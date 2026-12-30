variable "name_prefix" {
  type        = string
  description = "Prefix for resource names."
}

variable "vpc_id" {
  type        = string
  description = "VPC for the service and its security group."
}

variable "vpc_cidr" {
  type        = string
  description = "VPC CIDR, used to limit egress."
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Private subnets for the tasks. Tasks get no public IP."
}

variable "image_uri" {
  type        = string
  description = "Full image URI with an immutable tag."
}

variable "kms_key_arn" {
  type        = string
  description = "KMS key for log encryption and secret decryption."
}

variable "secret_arn" {
  type        = string
  description = "Secrets Manager secret read by the execution role only."
}

variable "log_retention_days" {
  type        = number
  description = "CloudWatch log retention in days."
}

variable "desired_count" {
  type        = number
  description = "Number of tasks."
}

variable "cpu" {
  type        = number
  description = "Fargate CPU units."
  default     = 256
}

variable "memory" {
  type        = number
  description = "Fargate memory in MiB."
  default     = 512
}
