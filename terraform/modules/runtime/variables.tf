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
  description = "VPC CIDR, used to limit HTTPS egress to the VPC endpoints."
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

variable "container_port" {
  type        = number
  description = "Port the API listens on. Only the load balancer may connect to it."
}

variable "alb_security_group_id" {
  type        = string
  description = "Security group of the load balancer; the only source allowed into the tasks."
}

variable "target_group_arn" {
  type        = string
  description = "Load balancer target group the service registers tasks into."
}

variable "load_balancer_enabled" {
  type        = bool
  description = "True when the load balancer has an HTTPS listener that forwards to the target group."
}

variable "database_security_group_id" {
  type        = string
  description = "Security group of Aurora; the only database the tasks may reach."
}

variable "database_secret_arn" {
  type        = string
  description = "Secrets Manager secret with the RDS-managed database credentials. Read by the execution role only."
}

variable "bucket_arn" {
  type        = string
  description = "Artifact bucket ARN, the only bucket the task role may use."
}

variable "queue_arn" {
  type        = string
  description = "Events queue ARN, the only queue the task role may use."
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
