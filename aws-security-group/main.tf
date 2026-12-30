locals {
  create_security_group = var.create_security_group == null ? var.existing_security_group_id == null : var.create_security_group
  security_group_id     = local.create_security_group ? aws_security_group.this[0].id : data.aws_security_group.existing[0].id
  security_group_arn    = local.create_security_group ? aws_security_group.this[0].arn : data.aws_security_group.existing[0].arn
  all_rules             = concat(values(var.ingress_rules), values(var.egress_rules))

  valid_rule_shapes = alltrue([
    for rule in local.all_rules : length(rule) >= 4
  ])
  valid_protocols = alltrue([
    for rule in local.all_rules : length(rule) < 4 ? false : (
      contains(["tcp", "udp", "icmp", "icmpv6", "-1"], lower(rule[0])) ||
      (can(regex("^(0|[1-9][0-9]{0,2})$", rule[0])) ? tonumber(rule[0]) <= 255 : false)
    )
  ])
  valid_ports = alltrue([
    for rule in local.all_rules : length(rule) < 4 ? false : (
      can(regex("^-?[0-9]+$", rule[1])) && can(regex("^-?[0-9]+$", rule[2])) ? (
        contains(["tcp", "udp", "6", "17"], lower(rule[0])) ? (
          tonumber(rule[1]) >= 0 && tonumber(rule[2]) <= 65535 && tonumber(rule[1]) <= tonumber(rule[2])
          ) : contains(["icmp", "icmpv6", "1", "58"], lower(rule[0])) ? (
          tonumber(rule[1]) >= -1 && tonumber(rule[1]) <= 255 &&
          tonumber(rule[2]) >= -1 && tonumber(rule[2]) <= 255 &&
          (tonumber(rule[1]) != -1 || tonumber(rule[2]) == -1)
          ) : (
          tonumber(rule[1]) == 0 && tonumber(rule[2]) == 0
        )
      ) : false
    )
  ])
  valid_targets = alltrue(flatten([
    for rule in local.all_rules : length(rule) < 4 ? [false] : [
      for target in slice(rule, 3, length(rule)) : (
        can(cidrnetmask(target)) ? (
          target == "${cidrhost(target, 0)}/${split("/", target)[1]}" &&
          !contains(["icmpv6", "58"], lower(rule[0]))
        ) : can(regex("^sg-([0-9a-f]{8}|[0-9a-f]{17})$", target))
      )
    ]
  ]))

  ingress = {
    for entry in flatten([
      for name, rule in var.ingress_rules : length(rule) < 4 ? [] : [
        for index, target in slice(rule, 3, length(rule)) : {
          key      = "${name}:${index}"
          protocol = lower(rule[0])
          from     = try(tonumber(rule[1]), null)
          to       = try(tonumber(rule[2]), null)
          target   = target
        }
      ]
    ]) : entry.key => entry
  }
  egress = {
    for entry in flatten([
      for name, rule in var.egress_rules : length(rule) < 4 ? [] : [
        for index, target in slice(rule, 3, length(rule)) : {
          key      = "${name}:${index}"
          protocol = lower(rule[0])
          from     = try(tonumber(rule[1]), null)
          to       = try(tonumber(rule[2]), null)
          target   = target
        }
      ]
    ]) : entry.key => entry
  }
}

resource "terraform_data" "rules_guard" {
  lifecycle {
    precondition {
      condition     = local.valid_rule_shapes
      error_message = "Each rule must contain a protocol, two ports, and at least one source or destination."
    }
    precondition {
      condition     = local.valid_protocols
      error_message = "Use tcp, udp, icmp, icmpv6, -1, or an IP protocol number from 0 to 255."
    }
    precondition {
      condition     = local.valid_ports
      error_message = "Use valid TCP/UDP port ranges, ICMP type/code values, or 0/0 for other protocols."
    }
    precondition {
      condition     = local.valid_targets
      error_message = "Targets must be canonical IPv4 CIDRs or security group IDs; ICMPv6 cannot use IPv4 CIDRs."
    }
  }
}

resource "aws_security_group" "this" {
  count       = local.create_security_group ? 1 : 0
  name        = var.name
  description = var.description
  vpc_id      = var.vpc_id
  tags        = var.tags

  lifecycle {
    precondition {
      condition     = var.existing_security_group_id == null && (var.name == null ? false : trimspace(var.name) != "") && (var.vpc_id == null ? false : trimspace(var.vpc_id) != "")
      error_message = "Creating a security group requires name and vpc_id and no existing_security_group_id."
    }
  }
}

moved {
  from = aws_security_group.this
  to   = aws_security_group.this[0]
}

data "aws_security_group" "existing" {
  count  = local.create_security_group ? 0 : 1
  id     = var.existing_security_group_id
  name   = var.name
  vpc_id = var.vpc_id

  lifecycle {
    precondition {
      condition     = var.existing_security_group_id != null
      error_message = "Using an existing security group requires existing_security_group_id."
    }
  }
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each = local.ingress

  security_group_id            = local.security_group_id
  ip_protocol                  = each.value.protocol
  from_port                    = contains(["tcp", "udp", "icmp", "icmpv6", "1", "6", "17", "58"], each.value.protocol) ? each.value.from : null
  to_port                      = contains(["tcp", "udp", "icmp", "icmpv6", "1", "6", "17", "58"], each.value.protocol) ? each.value.to : null
  cidr_ipv4                    = can(cidrnetmask(each.value.target)) ? each.value.target : null
  referenced_security_group_id = can(cidrnetmask(each.value.target)) ? null : each.value.target
  tags                         = var.tags

  depends_on = [terraform_data.rules_guard]
}

resource "aws_vpc_security_group_egress_rule" "this" {
  for_each = local.egress

  security_group_id            = local.security_group_id
  ip_protocol                  = each.value.protocol
  from_port                    = contains(["tcp", "udp", "icmp", "icmpv6", "1", "6", "17", "58"], each.value.protocol) ? each.value.from : null
  to_port                      = contains(["tcp", "udp", "icmp", "icmpv6", "1", "6", "17", "58"], each.value.protocol) ? each.value.to : null
  cidr_ipv4                    = can(cidrnetmask(each.value.target)) ? each.value.target : null
  referenced_security_group_id = can(cidrnetmask(each.value.target)) ? null : each.value.target
  tags                         = var.tags

  depends_on = [terraform_data.rules_guard]
}
