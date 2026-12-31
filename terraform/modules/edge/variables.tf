variable "name_prefix" {
  type        = string
  description = "Prefix for resource names."
}

variable "vpc_id" {
  type        = string
  description = "VPC for the load balancer and its target group."
}

variable "vpc_cidr" {
  type        = string
  description = "VPC CIDR; the load balancer may send traffic only to the API port inside it."
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "Public subnets for the internet-facing load balancer."
}

variable "container_port" {
  type        = number
  description = "Port the API listens on in its tasks."
}

variable "certificate_arn" {
  type        = string
  description = "ACM certificate ARN for the HTTPS listener. Empty means no HTTPS listener and no reachable service."

  validation {
    condition     = can(regex("^(arn:aws[a-z-]*:acm:[a-z0-9-]+:[0-9]{12}:certificate/[A-Za-z0-9-]+)?$", var.certificate_arn))
    error_message = "certificate_arn must be empty or an ACM certificate ARN."
  }
}

variable "kms_key_arn" {
  type        = string
  description = "KMS key for the WAF log group."
}

variable "log_retention_days" {
  type        = number
  description = "CloudWatch log retention for WAF logs, in days."
}

variable "access_log_retention_days" {
  type        = number
  description = "Days to keep ALB access logs before they expire."
  default     = 90
}

variable "rate_limit_per_ip" {
  type        = number
  description = "Requests per source IP in a five-minute window before WAF blocks it."
  default     = 2000
}

variable "deletion_protection" {
  type        = bool
  description = "Enable deletion protection on the load balancer."
}
