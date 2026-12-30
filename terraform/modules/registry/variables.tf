variable "name_prefix" {
  type        = string
  description = "Prefix for the repository name."
}

variable "kms_key_arn" {
  type        = string
  description = "KMS key used to encrypt images at rest."
}

variable "keep_image_count" {
  type        = number
  description = "Number of images the lifecycle policy keeps."
}
