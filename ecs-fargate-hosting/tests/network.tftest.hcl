mock_provider "aws" {
  mock_data "aws_region" {
    defaults = {
      region = "eu-west-2"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_vpc" {
    defaults = {
      cidr_block_associations      = []
      ipv6_cidr_block_associations = []
    }
  }
}

variables {
  service_name = "test"
  cluster_arn  = "arn:aws:ecs:eu-west-2:123456789012:cluster/test"
  image_uri    = "123456789012.dkr.ecr.eu-west-2.amazonaws.com/test:1"
  vpc_id       = "vpc-12345678"
  subnet_ids   = ["subnet-12345678"]
}

run "default_egress_preserved" {
  command = plan

  assert {
    condition = anytrue([
      for rule in aws_security_group.service.egress :
      rule.ipv6_cidr_blocks == null ? false : contains(rule.ipv6_cidr_blocks, "::/0")
    ])
    error_message = "Existing callers must retain unrestricted IPv6 egress by default."
  }
}

run "disable_ipv6_and_allow_database" {
  command = plan

  variables {
    allow_ipv6_egress = false
    tcp_security_group_egress = {
      security_group_id = "sg-database"
      port              = 5432
    }
  }

  assert {
    condition = (
      alltrue([for rule in aws_security_group.service.egress : rule.ipv6_cidr_blocks == null ? true : length(rule.ipv6_cidr_blocks) == 0]) &&
      anytrue([
        for rule in aws_security_group.service.egress :
        rule.security_groups == null ? false : (
          rule.protocol == "tcp" && rule.from_port == 5432 && rule.to_port == 5432 &&
          contains(rule.security_groups, "sg-database")
        )
      ]) &&
      anytrue([
        for rule in aws_security_group.service.egress :
        rule.cidr_blocks == null ? false : contains(rule.cidr_blocks, "10.0.0.0/8")
      ])
    )
    error_message = "Disable IPv6 egress, add database TCP egress, and preserve existing IPv4 egress."
  }
}

run "reject_invalid_database_port" {
  command = plan

  variables {
    tcp_security_group_egress = {
      security_group_id = "sg-database"
      port              = 0
    }
  }

  expect_failures = [var.tcp_security_group_egress]
}
