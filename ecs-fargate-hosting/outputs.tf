output "service_arn" {
  description = "ARN of the ECS service."
  value       = aws_ecs_service.service.id
}

output "task_definition_arn" {
  description = "ARN of the ECS task definition."
  value       = aws_ecs_task_definition.service.arn
}

output "execution_role_arn" {
  description = "ARN of the task execution role."
  value       = aws_iam_role.execution.arn
}

output "log_group_name" {
  description = "CloudWatch log group used by the container."
  value       = aws_cloudwatch_log_group.service.name
}

output "security_group_id" {
  description = "ID of the security group attached to Fargate tasks."
  value       = aws_security_group.service.id
}
