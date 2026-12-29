variable "name" {
  description = "Security group name, unique within the VPC."
  type        = string

  validation {
    condition     = length(trimspace(var.name)) > 0 && length(var.name) <= 255 && !startswith(lower(var.name), "sg-")
    error_message = "name must be non-empty, at most 255 characters, and not start with sg-."
  }
}

variable "description" {
  description = "Security group description."
  type        = string
  default     = "Managed by Terraform"
}

variable "vpc_id" {
  description = "VPC in which to create the security group."
  type        = string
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
