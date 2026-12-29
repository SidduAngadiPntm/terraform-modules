# AWS security group

Creates a VPC security group with separately managed ingress and egress rules.
Both rule maps default to empty: no inbound or outbound traffic is permitted
until rules are supplied. Security groups are stateful, so response traffic
to an allowed connection is permitted automatically.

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
or other Terraform resources; mixed ownership can cause conflicts. Changes
to the group name or description may replace the group and disrupt attached
resources. This module creates no AWS resources until a caller applies it.
