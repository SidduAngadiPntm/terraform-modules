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

output "target_group_arn" {
  description = "ARN of the ALB target group, or null when ALB routing is disabled."
  value       = try(aws_lb_target_group.service[0].arn, null)
}

output "listener_rule_arn" {
  description = "ARN of the host-based listener rule, or null when ALB routing is disabled."
  value       = try(aws_lb_listener_rule.service[0].arn, null)
}
