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
  description = "Optional ALB security group allowed to reach the container port; if null, VPC CIDRs are allowed."
  type        = string
  default     = null

  validation {
    condition     = var.alb_security_group_id == null ? true : trimspace(var.alb_security_group_id) != ""
    error_message = "alb_security_group_id must be null or a non-empty security group ID."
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

variable "log_retention_days" {
  description = "CloudWatch Logs retention in days."
  type        = number
  default     = 2
}

variable "tags" {
  description = "Tags applied to supported resources."
  type        = map(string)
  default     = {}
}
