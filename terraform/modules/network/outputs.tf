output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "private_subnet_ids" {
  description = "IDs of the private application subnets, one per zone."
  value       = aws_subnet.private_app[*].id
}
