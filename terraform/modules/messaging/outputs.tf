output "queue_arn" {
  description = "Events queue ARN, used by the task role."
  value       = aws_sqs_queue.events.arn
}

output "queue_name" {
  description = "Events queue name, used by CloudWatch dimensions."
  value       = aws_sqs_queue.events.name
}

output "queue_url" {
  description = "Events queue URL."
  value       = aws_sqs_queue.events.id
}

output "dead_letter_queue_name" {
  description = "Dead-letter queue name."
  value       = aws_sqs_queue.dead_letter.name
}
