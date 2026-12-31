variable "name_prefix" {
  type        = string
  description = "Prefix for the dashboard name."
}

variable "aws_region" {
  type        = string
  description = "Region the metrics come from."
}

variable "alb_arn_suffix" {
  type        = string
  description = "Load balancer ARN suffix."
}

variable "waf_metric_name" {
  type        = string
  description = "WAF web ACL name used as the WebACL dimension."
}

variable "cluster_name" {
  type        = string
  description = "ECS cluster name."
}

variable "service_name" {
  type        = string
  description = "ECS service name."
}

variable "queue_name" {
  type        = string
  description = "Events queue name."
}

variable "dead_letter_queue_name" {
  type        = string
  description = "Dead-letter queue name."
}

variable "db_cluster_id" {
  type        = string
  description = "Aurora cluster identifier."
}
