output "vpc_id" {
  description = "VPC ID for this environment."
  value       = module.network.vpc_id
}

output "ecr_repository_url" {
  description = "ECR repository URL for the agent API image."
  value       = module.registry.repository_url
}

output "ecr_repository_name" {
  description = "ECR repository name, used by scripts/rollback.sh to check that a tag exists."
  value       = module.registry.repository_name
}

output "ecs_cluster_name" {
  description = "ECS cluster name."
  value       = module.runtime.cluster_name
}

output "ecs_service_name" {
  description = "ECS service running the agent API."
  value       = module.runtime.service_name
}

output "log_group_name" {
  description = "CloudWatch log group for the agent API."
  value       = module.runtime.log_group_name
}

output "alb_dns_name" {
  description = "Public DNS name of the load balancer behind WAF."
  value       = module.edge.alb_dns_name
}

output "https_enabled" {
  description = "True when a certificate is set and the HTTPS listener exists."
  value       = module.edge.https_enabled
}

output "aurora_endpoint" {
  description = "Aurora writer endpoint (hostname only). The password is in Secrets Manager, not in outputs."
  value       = module.database.endpoint
}

output "database_secret_arn" {
  description = "Secrets Manager ARN of the RDS-managed database credentials."
  value       = module.database.master_user_secret_arn
}

output "artifact_bucket_name" {
  description = "Encrypted artifact bucket."
  value       = module.storage.bucket_name
}

output "events_queue_url" {
  description = "Events queue URL."
  value       = module.messaging.queue_url
}

output "cognito_user_pool_id" {
  description = "Cognito user pool ID."
  value       = module.identity.user_pool_id
}

output "cognito_ui_client_id" {
  description = "Cognito app client ID for the React UI."
  value       = module.identity.ui_client_id
}

output "dashboard_name" {
  description = "CloudWatch dashboard for the platform."
  value       = "${var.name_prefix}-platform"
}
