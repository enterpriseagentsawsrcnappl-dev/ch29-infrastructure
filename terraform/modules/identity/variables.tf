variable "name_prefix" {
  type        = string
  description = "Prefix for resource names."
}

variable "deletion_protection" {
  type        = bool
  description = "Block deletion of the user pool."
}
