output "alb_arn" {
  description = "ARN of the load balancer."
  value       = aws_lb.this.arn
}

output "alb_arn_suffix" {
  description = "ARN suffix used by CloudWatch dimensions."
  value       = aws_lb.this.arn_suffix
}

output "alb_dns_name" {
  description = "DNS name of the load balancer."
  value       = aws_lb.this.dns_name
}

output "alb_security_group_id" {
  description = "Security group on the load balancer, allowed into the API tasks."
  value       = aws_security_group.alb.id
}

output "target_group_arn" {
  description = "Target group that the ECS service registers tasks into."
  value       = aws_lb_target_group.api.arn
}

output "target_group_arn_suffix" {
  description = "Target group ARN suffix used by CloudWatch dimensions."
  value       = aws_lb_target_group.api.arn_suffix
}

output "https_enabled" {
  description = "True when the HTTPS listener exists."
  value       = local.https_enabled
}

output "waf_log_group_name" {
  description = "CloudWatch log group that receives WAF logs."
  value       = aws_cloudwatch_log_group.waf.name
}

output "waf_web_acl_arn" {
  description = "ARN of the WAF web ACL attached to the load balancer."
  value       = aws_wafv2_web_acl.this.arn
}
