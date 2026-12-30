output "repository_url" {
  description = "Repository URL without a tag."
  value       = aws_ecr_repository.app.repository_url
}

output "repository_name" {
  description = "Repository name."
  value       = aws_ecr_repository.app.name
}
