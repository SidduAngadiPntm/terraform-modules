variable "name" {
  description = "Unique cluster name, including the environment."
  type        = string

  validation {
    condition     = length(var.name) <= 56 && can(regex("^[A-Za-z]([A-Za-z0-9-]*[A-Za-z0-9])?$", var.name)) && !can(regex("--", var.name))
    error_message = "name must be 1-56 letters, digits, or hyphens, start with a letter, and contain no consecutive or trailing hyphens."
  }
}

variable "vpc_id" {
  description = "VPC containing the private database subnets and approved clients."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnet IDs in at least two Availability Zones."
  type        = set(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "Provide at least two private subnet IDs in different Availability Zones."
  }
}

variable "client_security_group_ids" {
  description = "Security groups of clients allowed to connect to PostgreSQL."
  type        = set(string)

  validation {
    condition     = length(var.client_security_group_ids) > 0
    error_message = "Provide at least one client security group ID."
  }
}

variable "engine_version" {
  description = "Aurora PostgreSQL engine version supporting Serverless v2 in the target region."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+$", var.engine_version))
    error_message = "Provide an Aurora PostgreSQL major.minor engine version."
  }
}

variable "database_name" {
  description = "Name of the database created with the cluster."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,62}$", var.database_name))
    error_message = "database_name must start with a letter and contain at most 63 letters, digits, or underscores."
  }
}

variable "master_username" {
  description = "Database administrator username; its password is managed by AWS Secrets Manager."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,62}$", var.master_username))
    error_message = "master_username must start with a letter and contain at most 63 letters, digits, or underscores."
  }
}

variable "min_capacity" {
  description = "Minimum Aurora capacity units, in increments of 0.5."
  type        = number
  default     = 0.5

  validation {
    condition     = var.min_capacity >= 0.5 && var.min_capacity <= 256 && floor(var.min_capacity * 2) == var.min_capacity * 2
    error_message = "min_capacity must be between 0.5 and 256 ACUs in increments of 0.5."
  }
}

variable "max_capacity" {
  description = "Maximum Aurora capacity units, in increments of 0.5."
  type        = number
  default     = 2

  validation {
    condition     = var.max_capacity >= 1 && var.max_capacity <= 256 && floor(var.max_capacity * 2) == var.max_capacity * 2
    error_message = "max_capacity must be between 1 and 256 ACUs in increments of 0.5."
  }
}

variable "backup_retention_days" {
  description = "Number of days to retain automated backups."
  type        = number
  default     = 7

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35 && floor(var.backup_retention_days) == var.backup_retention_days
    error_message = "backup_retention_days must be an integer from 1 to 35."
  }
}

variable "deletion_protection" {
  description = "Prevent deletion of the cluster until explicitly disabled."
  type        = bool
  default     = true
}

variable "final_snapshot_identifier" {
  description = "Unique identifier for the mandatory final snapshot when the cluster is deleted."
  type        = string

  validation {
    condition     = length(var.final_snapshot_identifier) <= 63 && can(regex("^[A-Za-z]([A-Za-z0-9-]*[A-Za-z0-9])?$", var.final_snapshot_identifier)) && !can(regex("--", var.final_snapshot_identifier))
    error_message = "final_snapshot_identifier must be 1-63 letters, digits, or hyphens, start with a letter, and contain no consecutive or trailing hyphens."
  }
}

variable "tags" {
  description = "Tags applied to supported database resources."
  type        = map(string)
  default     = {}
}
