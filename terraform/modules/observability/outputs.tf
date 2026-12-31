output "dashboard_name" {
  description = "Name of the platform CloudWatch dashboard."
  value       = aws_cloudwatch_dashboard.platform.dashboard_name
}
