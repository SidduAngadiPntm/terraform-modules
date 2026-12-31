variable "name" {
  description = "Name for the Client VPN endpoint and its connection log group."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9._-]{1,80}$", var.name))
    error_message = "name must contain 1-80 letters, digits, dots, underscores or hyphens."
  }
}

variable "vpc_id" {
  description = "ID of the VPC containing the target subnets and VPN security groups."
  type        = string

  validation {
    condition     = trimspace(var.vpc_id) != ""
    error_message = "vpc_id must not be empty."
  }
}

variable "subnet_ids" {
  description = "Map of stable names to VPC target subnet IDs; use different Availability Zones."
  type        = map(string)

  validation {
    condition = (
      length(var.subnet_ids) > 0 &&
      alltrue([for id in values(var.subnet_ids) : trimspace(id) != ""]) &&
      length(distinct(values(var.subnet_ids))) == length(var.subnet_ids)
    )
    error_message = "subnet_ids must contain at least one non-empty, distinct subnet ID."
  }
}

variable "security_group_ids" {
  description = "Existing VPC security groups to attach to the Client VPN endpoint."
  type        = list(string)

  validation {
    condition = (
      length(var.security_group_ids) > 0 &&
      alltrue([for id in var.security_group_ids : trimspace(id) != ""]) &&
      length(distinct(var.security_group_ids)) == length(var.security_group_ids)
    )
    error_message = "security_group_ids must contain at least one non-empty, distinct security group ID."
  }
}

variable "client_cidr_block" {
  description = "Non-overlapping, canonical IPv4 client address range, with a prefix between /12 and /22."
  type        = string

  validation {
    condition = try(
      cidrnetmask(var.client_cidr_block) != "" &&
      cidrhost(var.client_cidr_block, 0) == split("/", var.client_cidr_block)[0] &&
      tonumber(split("/", var.client_cidr_block)[1]) >= 12 &&
      tonumber(split("/", var.client_cidr_block)[1]) <= 22,
      false
    )
    error_message = "client_cidr_block must be a canonical IPv4 CIDR between /12 and /22."
  }
}

variable "server_certificate_arn" {
  description = "ARN of the server certificate in ACM in the endpoint's Region."
  type        = string

  validation {
    condition     = can(regex("^arn:[^:]+:acm:[^:]+:[0-9]{12}:certificate/[^/]+$", var.server_certificate_arn))
    error_message = "server_certificate_arn must be a full ACM certificate ARN."
  }
}

variable "client_certificate_arn" {
  description = "ACM certificate ARN identifying the CA used to authenticate client certificates."
  type        = string

  validation {
    condition     = can(regex("^arn:[^:]+:acm:[^:]+:[0-9]{12}:certificate/[^/]+$", var.client_certificate_arn))
    error_message = "client_certificate_arn must be a full ACM certificate ARN."
  }
}

variable "authorization_cidrs" {
  description = "Map of stable names to IPv4 destination CIDRs authorized for all certificate-authenticated clients."
  type        = map(string)

  validation {
    condition = (
      length(var.authorization_cidrs) > 0 &&
      length(distinct(values(var.authorization_cidrs))) == length(var.authorization_cidrs) &&
      alltrue([
        for cidr in values(var.authorization_cidrs) :
        try(cidrnetmask(cidr) != "" && cidrhost(cidr, 0) == split("/", cidr)[0] && cidr != "0.0.0.0/0", false)
      ])
    )
    error_message = "authorization_cidrs must contain distinct canonical IPv4 CIDRs and must not include 0.0.0.0/0."
  }
}

variable "dns_servers" {
  description = "Up to two DNS server IPv4 addresses reachable through the VPN; empty uses the client's DNS."
  type        = list(string)
  default     = []

  validation {
    condition = (
      length(var.dns_servers) <= 2 &&
      length(distinct(var.dns_servers)) == length(var.dns_servers) &&
      alltrue([for address in var.dns_servers : can(cidrnetmask("${address}/32"))])
    )
    error_message = "dns_servers must contain at most two distinct IPv4 addresses."
  }
}

variable "transport_protocol" {
  description = "VPN transport protocol."
  type        = string
  default     = "udp"

  validation {
    condition     = contains(["udp", "tcp"], var.transport_protocol)
    error_message = "transport_protocol must be udp or tcp."
  }
}

variable "vpn_port" {
  description = "VPN listener port."
  type        = number
  default     = 443

  validation {
    condition     = contains([443, 1194], var.vpn_port)
    error_message = "vpn_port must be 443 or 1194."
  }
}

variable "log_retention_days" {
  description = "CloudWatch connection log retention in days."
  type        = number
  default     = 30

  validation {
    condition = contains(
      [1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653],
      var.log_retention_days
    )
    error_message = "log_retention_days must be a CloudWatch Logs supported retention period."
  }
}

variable "tags" {
  description = "Tags applied to supported resources."
  type        = map(string)
  default     = {}
}
