variable "name" {
  description = "Name for a new group, or an optional matching filter for an existing group."
  type        = string
  default     = null

  validation {
    condition     = var.name == null ? true : length(trimspace(var.name)) > 0 && length(var.name) <= 255 && !startswith(lower(var.name), "sg-")
    error_message = "name must be null or non-empty, at most 255 characters, and not start with sg-."
  }
}

variable "description" {
  description = "Security group description."
  type        = string
  default     = "Managed by Terraform"
}

variable "vpc_id" {
  description = "VPC for a new group, or an optional matching filter for an existing group."
  type        = string
  default     = null
}

variable "existing_security_group_id" {
  description = "ID of an existing group to receive the rules, or null to create a group."
  type        = string
  default     = null

  validation {
    condition     = var.existing_security_group_id == null ? true : can(regex("^sg-([0-9a-f]{8}|[0-9a-f]{17})$", var.existing_security_group_id))
    error_message = "existing_security_group_id must be null or a valid security group ID."
  }
}

variable "create_security_group" {
  description = "Override automatic mode selection; set to false when the existing ID is unknown until apply."
  type        = bool
  default     = null
}

variable "ingress_rules" {
  description = "Map of rule names to [protocol, from_port, to_port, IPv4 CIDR or security group ID, ...]."
  type        = map(list(string))
  default     = {}
}

variable "egress_rules" {
  description = "Map of rule names to [protocol, from_port, to_port, IPv4 CIDR or security group ID, ...]."
  type        = map(list(string))
  default     = {}
}

variable "tags" {
  description = "Tags applied to the security group and its rules."
  type        = map(string)
  default     = {}
}
