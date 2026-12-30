# AWS security group

Creates a VPC security group or uses an existing one, with separately managed
ingress and egress rules. Both rule maps default to empty. A newly created
group has no ingress or egress rules unless supplied. An existing group keeps
all of its existing rules, including any default egress rules. Security
groups are stateful, so response traffic to an allowed connection is permitted
automatically.

Each map value is a string array:

```text
[protocol, from_port_or_type, to_port_or_code, target, ...]
```

Provide one or more targets per rule. A target is a canonical IPv4 CIDR or
an AWS security group ID. Ingress targets are sources; egress targets are
destinations. Each target becomes a separate AWS rule. IPv6 CIDRs, prefix
list IDs and self-referencing rules are not supported by this module.

```hcl
module "application_security_group" {
  source = "./aws-security-group"

  name        = "example-application"
  description = "Application ingress and database egress"
  vpc_id      = var.vpc_id

  ingress_rules = {
    https = ["tcp", "443", "443", "10.10.0.0/16", var.alb_security_group_id]
  }
  egress_rules = {
    database = ["tcp", "5432", "5432", var.database_security_group_id]
    dns      = ["udp", "53", "53", "10.10.0.0/16"]
  }

  tags = { Environment = "dev" }
}
```

To add rules to an existing group, pass its ID instead of `name` and `vpc_id`:

```hcl
module "existing_database_rules" {
  source = "./aws-security-group"

  existing_security_group_id = "sg-0123456789abcdef0"
  ingress_rules = {
    application = ["tcp", "5432", "5432", var.application_security_group_id]
  }
}
```

The module looks up the group and manages only the rules it creates; it does
not modify or delete the existing group or remove pre-existing rules. `name`
and `vpc_id`, if supplied in existing-group mode, are lookup filters and must
match. `description` does not change the existing group, and `tags` apply to
the new rules only. The Terraform identity needs `ec2:DescribeSecurityGroups`
as well as permissions to manage the rules.

If the existing ID is unknown until apply, set `create_security_group = false`
explicitly so Terraform can plan the resource count. Conversely, setting it
to `true` requires a new group's `name` and `vpc_id` and disallows an existing
ID. The default, `null`, automatically selects the mode from the ID.

**Do not switch an existing module instance from creating a group to using
an existing ID:** Terraform will plan to destroy the group it already
manages, even if the ID is the same. Keep its original configuration or use a
separate module instance; review a state migration separately if needed.
Existing rules are not imported automatically. Adding a rule that already
exists may fail with a duplicate-rule error; deliberately import or remove
that rule before managing it here.

TCP and UDP use inclusive ports from `0` to `65535`. ICMP and ICMPv6 use
type and code values from `-1` to `255`; type `-1` requires code `-1`.
ICMPv6 rules can reference a security group but cannot specify an IPv4 CIDR.
Use `-1` for all protocols, or an IP protocol number from `0` to `255`.
For `-1` and protocols other than TCP, UDP, ICMP and ICMPv6, specify `"0",
"0"` for the two port fields; the module omits ports in the AWS rule.

Keys identify rules in Terraform, and target list indices identify their
individual AWS rules. Reordering targets can replace rules; use stable names
and ordering. Avoid duplicate rules and broad CIDRs unless intended.
Referenced groups must be reachable and satisfy AWS VPC/peering restrictions;
the other side's security group, routes and network ACLs must also permit
the traffic. VPC DNS resolver traffic is treated specially by AWS.

Do not also manage this group's rules with inline `aws_security_group` blocks
or manage the same rules in other Terraform resources; mixed ownership can
cause conflicts. Changes to a created group's name or description may replace
the group and disrupt attached resources. This module creates no AWS
resources until a caller applies it.
