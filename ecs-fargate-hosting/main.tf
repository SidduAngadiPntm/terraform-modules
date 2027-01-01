data "aws_region" "current" {}

data "aws_prefix_list" "s3" {
  name = "com.amazonaws.${data.aws_region.current.region}.s3"
}

data "aws_vpc" "service" {
  id = var.vpc_id
}

data "aws_subnets" "private" {
  count = var.subnet_ids == null ? 1 : 0

  filter {
    name   = "vpc-id"
    values = [var.vpc_id]
  }

  tags = {
    type = "private"
  }

  lifecycle {
    postcondition {
      condition     = length(self.ids) > 0 && length(self.ids) <= 16
      error_message = "Private subnet discovery must return between 1 and 16 subnets."
    }
  }
}

resource "aws_security_group" "service" {
  name_prefix = "${var.service_name}-"
  description = "Fargate service security group"
  vpc_id      = var.vpc_id
  tags        = var.tags

  ingress {
    from_port       = var.container_port
    to_port         = var.container_port
    protocol        = "tcp"
    security_groups = var.alb_security_group_id == null ? [] : [var.alb_security_group_id]
    cidr_blocks = var.alb_security_group_id == null ? [
      for association in data.aws_vpc.service.cidr_block_associations : association.cidr_block
      if association.state == "associated"
    ] : []
    ipv6_cidr_blocks = var.alb_security_group_id == null ? [
      for association in data.aws_vpc.service.ipv6_cidr_block_associations : association.ipv6_cidr_block
      if association.state == "associated"
    ] : []
  }

  egress {
    from_port        = 0
    to_port          = 0
    protocol         = "-1"
    cidr_blocks      = ["10.0.0.0/8"]
    ipv6_cidr_blocks = var.allow_ipv6_egress ? ["::/0"] : []
  }

  dynamic "egress" {
    for_each = var.tcp_security_group_egress == null ? [] : [var.tcp_security_group_egress]

    content {
      from_port       = egress.value.port
      to_port         = egress.value.port
      protocol        = "tcp"
      security_groups = [egress.value.security_group_id]
    }
  }

  egress {
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    prefix_list_ids = [data.aws_prefix_list.s3.id]
  }

  lifecycle {
    precondition {
      condition     = var.route53_zone_id == null || var.alb != null
      error_message = "alb is required when route53_zone_id is set."
    }
  }
}

resource "aws_cloudwatch_log_group" "service" {
  name              = "/ecs/${var.service_name}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

resource "aws_iam_role" "execution" {
  name_prefix = "ecs-execution-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "execution_secrets" {
  count = length(var.secrets) > 0 ? 1 : 0
  role  = aws_iam_role.execution.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = distinct([for secret in values(var.secrets) : secret.secret_arn])
    }]
  })
}

data "aws_partition" "current" {}

resource "aws_lb_target_group" "service" {
  count = var.alb == null ? 0 : 1

  name_prefix = "ecs-"
  port        = var.container_port
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = var.vpc_id
  tags        = var.tags

  health_check {
    path = var.alb.health_check_path
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_lb_listener_rule" "service" {
  count = var.alb == null ? 0 : 1

  listener_arn = var.alb.listener_arn
  priority     = var.alb.priority
  tags         = var.tags

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.service[0].arn
  }

  condition {
    host_header {
      values = [var.alb.host_header]
    }
  }

  lifecycle {
    precondition {
      condition     = var.alb_security_group_id != null
      error_message = "alb_security_group_id is required when ALB routing is enabled."
    }
  }
}

data "aws_lb_listener" "dns" {
  count = var.route53_zone_id != null && var.alb != null ? 1 : 0
  arn   = var.alb.listener_arn
}

data "aws_lb" "dns" {
  count = var.route53_zone_id != null && var.alb != null ? 1 : 0
  arn   = data.aws_lb_listener.dns[0].load_balancer_arn
}

resource "aws_route53_record" "service" {
  count   = var.route53_zone_id != null && var.alb != null ? 1 : 0
  zone_id = var.route53_zone_id
  name    = var.alb.host_header
  type    = "A"

  alias {
    name                   = data.aws_lb.dns[0].dns_name
    zone_id                = data.aws_lb.dns[0].zone_id
    evaluate_target_health = true
  }
}

resource "aws_ecs_task_definition" "service" {
  family                   = var.service_name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = var.task_role_arn
  tags                     = var.tags

  container_definitions = jsonencode([{
    name      = var.service_name
    image     = var.image_uri
    essential = true
    portMappings = [{
      containerPort = var.container_port
      protocol      = "tcp"
    }]
    environment = [for name, value in var.environment : {
      name  = name
      value = value
    }]
    secrets = [for name, secret in var.secrets : {
      name      = name
      valueFrom = secret.value_from
    }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.service.name
        awslogs-region        = data.aws_region.current.name
        awslogs-stream-prefix = "ecs"
      }
    }
  }])

  lifecycle {
    precondition {
      condition     = length(setintersection(toset(keys(var.environment)), toset(keys(var.secrets)))) == 0
      error_message = "Container environment and secrets must not contain the same variable name."
    }
  }
}

resource "aws_ecs_service" "service" {
  name                               = var.service_name
  cluster                            = var.cluster_arn
  task_definition                    = aws_ecs_task_definition.service.arn
  desired_count                      = var.desired_count
  launch_type                        = "FARGATE"
  deployment_minimum_healthy_percent = var.deployment_minimum_healthy_percent
  deployment_maximum_percent         = var.deployment_maximum_percent
  tags                               = var.tags

  deployment_controller {
    type = "ECS"
  }

  network_configuration {
    subnets          = var.subnet_ids == null ? sort(data.aws_subnets.private[0].ids) : var.subnet_ids
    security_groups  = [aws_security_group.service.id]
    assign_public_ip = var.assign_public_ip
  }

  dynamic "load_balancer" {
    for_each = aws_lb_target_group.service

    content {
      target_group_arn = load_balancer.value.arn
      container_name   = var.service_name
      container_port   = var.container_port
    }
  }

  lifecycle {
    precondition {
      condition = var.desired_count == 0 || (
        floor(var.desired_count * var.deployment_maximum_percent / 100) >= var.desired_count + 1 ||
        ceil(var.desired_count * var.deployment_minimum_healthy_percent / 100) <= var.desired_count - 1
      )
      error_message = "The rolling deployment settings must allow ECS to start or stop at least one task for the configured desired_count."
    }
  }

  depends_on = [aws_iam_role_policy_attachment.execution, aws_iam_role_policy.execution_secrets, aws_lb_listener_rule.service]
}
