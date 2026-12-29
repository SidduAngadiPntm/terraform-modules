output "function_name" {
  description = "Lambda function name."
  value       = aws_lambda_function.this.function_name
}

output "function_arn" {
  description = "Lambda function ARN."
  value       = aws_lambda_function.this.arn
}

output "execution_role_name" {
  description = "Name of the Lambda execution role."
  value       = aws_iam_role.function.name
}

output "execution_role_arn" {
  description = "ARN of the Lambda execution role."
  value       = aws_iam_role.function.arn
}

output "log_group_name" {
  description = "CloudWatch log group for function invocations."
  value       = aws_cloudwatch_log_group.function.name
}
