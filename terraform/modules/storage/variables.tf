variable "name_prefix" {
  type        = string
  description = "Prefix for the bucket name."
}

variable "kms_key_arn" {
  type        = string
  description = "KMS key that encrypts every object by default."
}

variable "noncurrent_version_days" {
  type        = number
  description = "Days before superseded object versions expire."
  default     = 90
}
