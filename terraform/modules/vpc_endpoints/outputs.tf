output "endpoint_security_group_id" {
  description = "Security group on the interface endpoints."
  value       = aws_security_group.endpoints.id
}

output "interface_endpoint_services" {
  description = "Interface endpoint services created in this VPC."
  value       = sort(keys(aws_vpc_endpoint.interface))
}
