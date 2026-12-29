variable "function_name" {
  description = "Unique Lambda function name."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,64}$", var.function_name))
    error_message = "function_name must be 1-64 letters, digits, underscores, or hyphens."
  }
}

variable "filename" {
  description = "Path to an existing ZIP deployment package."
  type        = string
}

variable "handler" {
  description = "Python handler in module.function format."
  type        = string
  default     = "lambda_function.lambda_handler"
}

variable "runtime" {
  description = "AWS Lambda Python runtime identifier. Update deliberately after testing compatibility."
  type        = string
  default     = "python3.15"

  validation {
    condition     = can(regex("^python3\\.[0-9]+$", var.runtime))
    error_message = "runtime must be a Python Lambda runtime identifier, such as python3.15."
  }
}

variable "architecture" {
  description = "Instruction set architecture for the deployment package and its dependencies."
  type        = string
  default     = "x86_64"

  validation {
    condition     = contains(["x86_64", "arm64"], var.architecture)
    error_message = "architecture must be x86_64 or arm64."
  }
}

variable "timeout" {
  description = "Maximum execution time in seconds."
  type        = number
  default     = 30

  validation {
    condition     = var.timeout >= 1 && var.timeout <= 900 && floor(var.timeout) == var.timeout
    error_message = "timeout must be a whole number between 1 and 900 seconds."
  }
}

variable "memory_size" {
  description = "Lambda memory in MiB."
  type        = number
  default     = 128

  validation {
    condition     = var.memory_size >= 128 && var.memory_size <= 10240 && floor(var.memory_size) == var.memory_size
    error_message = "memory_size must be a whole number between 128 and 10240 MiB."
  }
}

variable "environment_variables" {
  description = "Non-secret Lambda environment variables; values are stored in Terraform state."
  type        = map(string)
  default     = {}
}

variable "vpc_config" {
  description = "Optional private subnet and security group IDs for VPC connectivity."
  type = object({
    subnet_ids         = set(string)
    security_group_ids = set(string)
  })
  default = null

  validation {
    condition     = var.vpc_config == null ? true : length(var.vpc_config.subnet_ids) > 0 && length(var.vpc_config.subnet_ids) <= 16 && length(var.vpc_config.security_group_ids) > 0 && length(var.vpc_config.security_group_ids) <= 5
    error_message = "vpc_config requires 1-16 subnet IDs and 1-5 security group IDs."
  }
}

variable "secret_arns" {
  description = "Secrets Manager secret ARNs the function may read. Pass ARNs, not secret values."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.secret_arns : can(regex("^arn:[^:]+:secretsmanager:[^:]+:[0-9]{12}:secret:[^:*?]+$", arn))])
    error_message = "secret_arns must contain full Secrets Manager secret ARNs without wildcards."
  }
}

variable "additional_policy_arns" {
  description = "Map of stable names to existing AWS-managed or customer-managed IAM policy ARNs to attach to the execution role."
  type        = map(string)
  default     = {}
}

variable "additional_inline_policies" {
  description = "Map of IAM inline policy names to JSON policy documents for the execution role."
  type        = map(string)
  default     = {}

  validation {
    condition = alltrue([
      for name, policy in var.additional_inline_policies :
      can(regex("^[A-Za-z0-9_+=,.@-]{1,128}$", name)) && can(jsondecode(policy))
    ])
    error_message = "Inline policy names must be valid IAM names up to 128 characters, and policy values must be valid JSON."
  }
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention in days."
  type        = number
  default     = 30

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a CloudWatch Logs supported retention period."
  }
}

variable "tags" {
  description = "Tags applied to supported resources."
  type        = map(string)
  default     = {}
}
