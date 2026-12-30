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
