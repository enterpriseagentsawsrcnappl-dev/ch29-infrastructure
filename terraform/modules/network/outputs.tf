output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "private_subnet_ids" {
  description = "IDs of the private application subnets, one per zone."
  value       = aws_subnet.private_app[*].id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets, used only by the load balancer."
  value       = aws_subnet.public[*].id
}

output "database_subnet_ids" {
  description = "IDs of the database subnets, one per zone."
  value       = aws_subnet.database[*].id
}

output "database_subnet_group_name" {
  description = "DB subnet group for Aurora."
  value       = aws_db_subnet_group.this.name
}

output "private_route_table_id" {
  description = "Private route table, which the S3 gateway endpoint attaches to."
  value       = aws_route_table.private.id
}
