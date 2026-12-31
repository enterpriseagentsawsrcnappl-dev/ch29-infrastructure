variable "name_prefix" {
  type        = string
  description = "Prefix for queue names."
}

variable "kms_key_arn" {
  type        = string
  description = "KMS key for message encryption at rest."
}

variable "max_receive_count" {
  type        = number
  description = "Receives before a message moves to the dead-letter queue."
  default     = 5
}
