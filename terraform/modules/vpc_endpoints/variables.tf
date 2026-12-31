variable "name_prefix" {
  type        = string
  description = "Prefix for resource names and tags."
}

variable "vpc_id" {
  type        = string
  description = "VPC that receives the endpoints."
}

variable "vpc_cidr" {
  type        = string
  description = "VPC CIDR; the only source allowed to reach the interface endpoints."
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Private subnets for the interface endpoints."
}

variable "private_route_table_id" {
  type        = string
  description = "Route table for the S3 gateway endpoint."
}
