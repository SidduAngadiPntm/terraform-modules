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
}
```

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
to any destination for image pulls, logging, and application traffic. The
provider identity needs `ec2:DescribeVpcs`, `ec2:DescribeVpcAttribute`, and
`ec2:DescribeRouteTables` permissions.

This module does not create a load balancer, networking, an ECR repository, or
an ECS cluster. Supplied subnets must belong to `vpc_id`. The log group
`/ecs/<service_name>` must not already be managed elsewhere.

Use `task_role_arn` for application AWS permissions. The execution role is
only for ECS to pull images and send logs. `environment` is for non-secret
values: its contents are stored in Terraform state and the task definition.
If a mutable image tag is reused, update the task definition or force a new ECS
deployment separately to pick up the new image.

The default task size is 256 CPU units and 512 MiB of memory. When overriding
these settings, use a valid [Fargate CPU and memory combination](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_definition_parameters.html#task_size).
