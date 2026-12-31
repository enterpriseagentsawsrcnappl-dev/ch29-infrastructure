output "security_group_id" {
  description = "Security group on the Aurora cluster."
  value       = aws_security_group.database.id
}

output "cluster_id" {
  description = "Aurora cluster identifier, used by CloudWatch dimensions."
  value       = aws_rds_cluster.this.id
}

output "endpoint" {
  description = "Writer endpoint (hostname only; the port is 5432)."
  value       = aws_rds_cluster.this.endpoint
}

output "master_user_secret_arn" {
  description = "ARN of the RDS-managed Secrets Manager secret holding the master credentials."
  value       = aws_rds_cluster.this.master_user_secret[0].secret_arn
}
