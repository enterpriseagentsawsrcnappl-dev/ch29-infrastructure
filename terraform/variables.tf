variable "aws_region" {
  type        = string
  description = "AWS region for every resource in the stack."
}

variable "environment" {
  type        = string
  description = "Environment name. Only dev and prod are defined."

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "name_prefix" {
  type        = string
  description = "Prefix for resource names. Use a different prefix per environment."
}

variable "vpc_cidr" {
  type        = string
  description = "VPC CIDR. Dev and prod must not overlap."
}

variable "az_count" {
  type        = number
  description = "Number of availability zones, each with a private application subnet."

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3 so the service survives a zone failure."
  }
}

variable "desired_count" {
  type        = number
  description = "Number of API tasks to run."

  validation {
    condition     = var.desired_count >= 1
    error_message = "desired_count must be at least 1."
  }
}

variable "keep_image_count" {
  type        = number
  description = "How many images the ECR lifecycle policy keeps. Older images are expired."
  default     = 20
}

variable "log_retention_days" {
  type        = number
  description = "CloudWatch log retention in days (applies to application, flow and WAF logs)."
}

variable "container_port" {
  type        = number
  description = "Port the API listens on in its container."
  default     = 8000
}

variable "certificate_arn" {
  type        = string
  description = "ACM certificate ARN for the HTTPS listener. Set by the pipeline with -var; empty means the service is not reachable."
  default     = ""
}

variable "database_instance_class" {
  type        = string
  description = "Aurora instance class."
}

variable "database_instance_count" {
  type        = number
  description = "Number of Aurora instances."
}

variable "backup_retention_days" {
  type        = number
  description = "Aurora automated backup retention in days."
}

variable "deletion_protection" {
  type        = bool
  description = "Deletion protection for the load balancer, database and user pool. True in prod."
}

variable "image_tag" {
  type        = string
  description = "Immutable image tag to deploy, normally the Git commit SHA. Passed by the pipeline with -var."

  validation {
    condition     = length(var.image_tag) > 0 && var.image_tag != "latest"
    error_message = "image_tag must be set and must not be the mutable tag latest."
  }
}
