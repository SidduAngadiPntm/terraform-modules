# ECS Fargate hosting

Creates an ECS Fargate service in an existing cluster using an existing ECR
image. The module creates a task definition, task execution role, task security
group, and CloudWatch log group. Configure the AWS provider in the calling
configuration; AWS provider version 6.60 or later (but less than 7.0) is
required.

```hcl
module "app" {
  source = "./ecs-fargate-hosting"

  service_name          = "app"
  cluster_arn           = "arn:aws:ecs:us-east-1:123456789012:cluster/example"
  image_uri             = "123456789012.dkr.ecr.us-east-1.amazonaws.com/app:v1"
  vpc_id                = "vpc-0123456789abcdef0"
  subnet_ids            = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
  alb_security_group_id = "sg-0123456789abcdef0"
  container_port        = 8080
  alb = {
    listener_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/example/0123456789abcdef/0123456789abcdef"
    host_header       = "app.example.com"
    priority          = 100
    health_check_path = "/health"
  }
}
```

For ALB routing, provide the existing listener ARN, the ALB security group
ID, a host header, and a priority unique to that listener. The module creates
an HTTP IP target group and a listener rule, and ECS registers task IPs
automatically. `health_check_path` defaults to `/`; it must return HTTP 200
when the ALB health checker sends a request using the target's private IP
address as the Host header. Configure DNS and the HTTPS listener certificate
separately. The existing ALB must allow outbound traffic to the container
port, and its VPC must have network connectivity to the tasks. If `alb` is
omitted, no target group or listener rule is created. The
`target_group_arn` and `listener_rule_arn` outputs are null in that case.

Set `route53_zone_id` to manage an A alias for `alb.host_header` pointing to
the listener's load balancer. Leave it null to leave DNS unmanaged. The zone
must contain the hostname and the HTTPS listener certificate must cover it.
The Terraform identity needs Route 53 record write access and permission to
describe the listener and load balancer.

To discover subnets instead, omit `subnet_ids` or set it to `null`. The module
selects subnets in `vpc_id` with the exact tag
`type = private`. Discovery fails if no subnets match or more than 16 match
(the ECS service limit). The provider identity needs `ec2:DescribeSubnets`
permission. An empty `subnet_ids` list is not accepted.

Push the image to ECR before starting the service. Tasks need network access to
ECR, its backing S3 storage, and CloudWatch Logs: provide NAT access, or the
appropriate VPC endpoints and DNS configuration. Alternatively, public subnets
with internet routing can use `assign_public_ip = true`. Security groups,
network ACLs, routes, and any VPC endpoint policies must permit the required
traffic. For cross-account ECR images, configure the repository policy to
allow the execution role to pull the image.

The task security group permits inbound TCP on `container_port` from
`alb_security_group_id` when supplied. Otherwise it permits that port from all
associated IPv4 and IPv6 CIDR blocks of the VPC. Outbound traffic is allowed
to `10.0.0.0/8` over IPv4, to the regional S3 managed prefix list over HTTPS,
and to `::/0` over IPv6. Routes and endpoint policies must also permit that
traffic. The provider identity needs `ec2:DescribeVpcs` and
`ec2:DescribePrefixLists` permissions.

Set `allow_ipv6_egress = false` to remove the unrestricted IPv6 rule. To add
outbound TCP access to a security group, set `tcp_security_group_egress` to an
object with `security_group_id` and `port`. This is an additional rule; it
does not restrict the existing IPv4 egress.

This module does not create a load balancer, networking, an ECR repository, or
an ECS cluster. It adds a rule to the existing listener, not a new listener.
Supplied subnets must belong to `vpc_id`. The log group
`/ecs/<service_name>` must not already be managed elsewhere.

Use `task_role_arn` for application AWS permissions. The execution role is
for ECS to pull images, send logs, and fetch configured secrets. `environment` is for non-secret
values: its contents are stored in Terraform state and the task definition.
For Secrets Manager, pass `secrets` as a map from environment variable names
to objects containing `secret_arn` (the base ARN for IAM) and `value_from`
(the ECS ARN, including a JSON key suffix when needed). The execution role
receives `secretsmanager:GetSecretValue` only for those base ARNs. Do not
pass secret values. If a secret uses a customer-managed KMS key, grant the
execution role decrypt access separately. Private tasks need a Secrets Manager
interface endpoint or another permitted network route. Secrets are resolved
when tasks start; after rotation, deploy new tasks to pick up the new value.
If a mutable image tag is reused, update the task definition or force a new ECS
deployment separately to pick up the new image.

The default task size is 256 CPU units and 512 MiB of memory. When overriding
these settings, use a valid [Fargate CPU and memory combination](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_definition_parameters.html#task_size).

## Rolling deployments

The ECS deployment controller replaces tasks using rolling updates.
`deployment_minimum_healthy_percent` defaults to 100 and
`deployment_maximum_percent` defaults to 200, matching the ECS service
defaults. Override them to control how many tasks can be stopped or started
during an update. ECS rounds the minimum up and the maximum down, so the
settings must allow at least one task to start or stop for the configured
`desired_count`. The check is skipped when `desired_count` is zero.

The defaults can require capacity for twice the desired task count during an
update. When an ALB is configured, new tasks must pass its target group health
check before ECS counts them as healthy. Automatic rollback is not enabled by
this module.
