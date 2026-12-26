output "cluster_arn" {
  description = "ARN of the Aurora cluster."
  value       = aws_rds_cluster.this.arn
}

output "endpoint" {
  description = "Writer endpoint of the Aurora cluster."
  value       = aws_rds_cluster.this.endpoint
}

output "port" {
  description = "PostgreSQL listener port."
  value       = aws_rds_cluster.this.port
}

output "database_name" {
  description = "Name of the database created in the cluster."
  value       = aws_rds_cluster.this.database_name
}

output "security_group_id" {
  description = "Security group attached to the database."
  value       = aws_security_group.database.id
}

output "master_secret_arn" {
  description = "ARN of the AWS-managed Secrets Manager administrator credential."
  value       = aws_rds_cluster.this.master_user_secret[0].secret_arn
}
