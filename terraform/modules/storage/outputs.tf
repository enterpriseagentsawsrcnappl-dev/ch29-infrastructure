output "bucket_name" {
  description = "Artifact bucket name."
  value       = aws_s3_bucket.artifacts.id
}

output "bucket_arn" {
  description = "Artifact bucket ARN, used by the task role."
  value       = aws_s3_bucket.artifacts.arn
}
