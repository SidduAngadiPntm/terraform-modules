output "endpoint_id" {
  description = "ID used to export a Client VPN configuration."
  value       = aws_ec2_client_vpn_endpoint.this.id
}

output "endpoint_arn" {
  description = "ARN of the Client VPN endpoint."
  value       = aws_ec2_client_vpn_endpoint.this.arn
}

output "dns_name" {
  description = "AWS-provided Client VPN endpoint DNS name."
  value       = aws_ec2_client_vpn_endpoint.this.dns_name
}

output "security_group_ids" {
  description = "Security groups attached to the Client VPN endpoint."
  value       = aws_ec2_client_vpn_endpoint.this.security_group_ids
}

output "connection_log_group_name" {
  description = "CloudWatch Logs group receiving Client VPN connection logs."
  value       = aws_cloudwatch_log_group.connections.name
}
