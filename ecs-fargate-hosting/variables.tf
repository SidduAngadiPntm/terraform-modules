variable "service_name" {
  description = "Name of the ECS service, task family, and container."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,63}$", var.service_name))
    error_message = "service_name must contain 1-63 letters, numbers, underscores, or hyphens."
  }
}

variable "cluster_arn" {
  description = "ARN of the existing ECS cluster."
  type        = string
}

variable "image_uri" {
  description = "URI of an existing ECR image, including a tag or digest."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for Fargate tasks. If null, private subnets are discovered using vpc_id."
  type        = list(string)
  default     = null

  validation {
    condition     = var.subnet_ids == null ? true : length(var.subnet_ids) > 0
    error_message = "subnet_ids must be null or contain at least one subnet."
  }
}

variable "vpc_id" {
  description = "VPC for the task security group and private subnet discovery."
  type        = string

  validation {
    condition     = var.vpc_id == null ? false : trimspace(var.vpc_id) != ""
    error_message = "vpc_id must not be null or empty."
  }
}

variable "alb_security_group_id" {
  description = "ALB security group allowed to reach the container port; required when alb is set. Otherwise, VPC CIDRs are allowed if null."
  type        = string
  default     = null

  validation {
    condition     = var.alb_security_group_id == null ? true : trimspace(var.alb_security_group_id) != ""
    error_message = "alb_security_group_id must be null or a non-empty security group ID."
  }
}

variable "allow_ipv6_egress" {
  description = "Allow outbound IPv6 traffic to ::/0."
  type        = bool
  default     = true
  nullable    = false
}

variable "tcp_security_group_egress" {
  description = "Optional outbound TCP destination security group and port."
  type = object({
    security_group_id = string
    port              = number
  })
  default = null

  validation {
    condition = var.tcp_security_group_egress == null ? true : (
      try(trimspace(var.tcp_security_group_egress.security_group_id) != "", false) &&
      try(var.tcp_security_group_egress.port >= 1 && var.tcp_security_group_egress.port <= 65535 && floor(var.tcp_security_group_egress.port) == var.tcp_security_group_egress.port, false)
    )
    error_message = "The outbound security group must be non-empty and its TCP port must be an integer from 1 to 65535."
  }
}

variable "alb" {
  description = "Optional host-based routing through an existing ALB listener. The priority must be unique on that listener."
  type = object({
    listener_arn      = string
    host_header       = string
    priority          = number
    health_check_path = optional(string, "/")
  })
  default = null

  validation {
    condition = var.alb == null ? true : (
      trimspace(var.alb.listener_arn) != "" &&
      length(var.alb.host_header) > 0 &&
      length(var.alb.host_header) <= 128 &&
      can(regex("^[A-Za-z0-9*?.-]+$", var.alb.host_header)) &&
      var.alb.priority >= 1 && var.alb.priority <= 50000 &&
      floor(var.alb.priority) == var.alb.priority &&
      startswith(var.alb.health_check_path, "/") &&
      length(var.alb.health_check_path) <= 1024
    )
    error_message = "Provide a listener ARN, a valid host header, an integer priority from 1 to 50000, and a health check path beginning with /."
  }
}

variable "route53_zone_id" {
  description = "Optional Route 53 hosted zone ID for an alias to the ALB host header."
  type        = string
  default     = null

  validation {
    condition     = var.route53_zone_id == null ? true : trimspace(var.route53_zone_id) != ""
    error_message = "route53_zone_id must be null or a non-empty hosted zone ID."
  }
}

variable "assign_public_ip" {
  description = "Assign public IP addresses to tasks in public subnets."
  type        = bool
  default     = false
}

variable "cpu" {
  description = "Fargate task CPU units. Must be compatible with memory."
  type        = number
  default     = 256
}

variable "memory" {
  description = "Fargate task memory in MiB. Must be compatible with CPU."
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Number of tasks to run."
  type        = number
  default     = 1

  validation {
    condition     = var.desired_count >= 0 && floor(var.desired_count) == var.desired_count
    error_message = "desired_count must be a non-negative integer."
  }
}

variable "deployment_minimum_healthy_percent" {
  description = "Minimum percentage of desired tasks that must remain healthy during a rolling deployment."
  type        = number
  default     = 100

  validation {
    condition     = var.deployment_minimum_healthy_percent >= 0 && var.deployment_minimum_healthy_percent <= 100 && floor(var.deployment_minimum_healthy_percent) == var.deployment_minimum_healthy_percent
    error_message = "deployment_minimum_healthy_percent must be an integer between 0 and 100."
  }
}

variable "deployment_maximum_percent" {
  description = "Maximum percentage of desired tasks allowed to run or start during a rolling deployment."
  type        = number
  default     = 200

  validation {
    condition     = var.deployment_maximum_percent >= 100 && floor(var.deployment_maximum_percent) == var.deployment_maximum_percent
    error_message = "deployment_maximum_percent must be an integer of at least 100."
  }
}

variable "container_port" {
  description = "TCP port exposed by the container."
  type        = number
  default     = 8000

  validation {
    condition     = var.container_port >= 1 && var.container_port <= 65535 && floor(var.container_port) == var.container_port
    error_message = "container_port must be an integer between 1 and 65535."
  }
}

variable "task_role_arn" {
  description = "Optional IAM role ARN for AWS API access by application code."
  type        = string
  default     = null
}

variable "environment" {
  description = "Non-secret environment variables for the container."
  type        = map(string)
  default     = {}
}

variable "secrets" {
  description = "ECS secret references keyed by environment variable name; values contain Secrets Manager ARNs, not secret values."
  type = map(object({
    value_from = string
    secret_arn = string
  }))
  default = {}

  validation {
    condition = alltrue([
      for secret in values(var.secrets) :
      trimspace(secret.secret_arn) != "" &&
      (secret.value_from == secret.secret_arn || startswith(secret.value_from, "${secret.secret_arn}:"))
    ])
    error_message = "Each secret must supply a non-empty Secrets Manager ARN and a value_from derived from that ARN."
  }
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention in days."
  type        = number
  default     = 0
}

variable "tags" {
  description = "Tags applied to supported resources."
  type        = map(string)
  default     = {}
}
