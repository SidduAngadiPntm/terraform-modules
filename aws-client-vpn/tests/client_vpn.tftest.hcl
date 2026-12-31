mock_provider "aws" {}

variables {
  name                   = "mudra-vpn"
  vpc_id                 = "vpc-0123456789abcdef0"
  subnet_ids             = { a = "subnet-0123456789abcdef0", b = "subnet-0123456789abcdef1" }
  security_group_ids     = ["sg-0123456789abcdef0"]
  client_cidr_block      = "172.20.0.0/22"
  server_certificate_arn = "arn:aws:acm:eu-west-2:123456789012:certificate/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
  client_certificate_arn = "arn:aws:acm:eu-west-2:123456789012:certificate/ffffffff-bbbb-cccc-dddd-eeeeeeeeeeee"
  authorization_cidrs    = { vpc = "10.10.0.0/16" }
}

run "certificate_only_endpoint" {
  command = plan

  assert {
    condition = (
      one(aws_ec2_client_vpn_endpoint.this.authentication_options).type == "certificate-authentication" &&
      one(aws_ec2_client_vpn_endpoint.this.authentication_options).root_certificate_chain_arn == var.client_certificate_arn &&
      aws_ec2_client_vpn_endpoint.this.split_tunnel &&
      aws_ec2_client_vpn_endpoint.this.connection_log_options[0].enabled
    )
    error_message = "The endpoint must use certificate authentication, split tunneling and connection logging."
  }

  assert {
    condition = (
      length(aws_ec2_client_vpn_network_association.this) == 2 &&
      aws_ec2_client_vpn_authorization_rule.this["vpc"].target_network_cidr == "10.10.0.0/16" &&
      aws_ec2_client_vpn_authorization_rule.this["vpc"].authorize_all_groups
    )
    error_message = "Each supplied subnet must be associated, and the supplied destination authorized."
  }
}

run "reject_invalid_client_range" {
  command = plan

  variables {
    client_cidr_block = "172.20.0.0/24"
  }

  expect_failures = [var.client_cidr_block]
}

run "reject_noncanonical_client_range" {
  command = plan

  variables {
    client_cidr_block = "172.20.0.1/22"
  }

  expect_failures = [var.client_cidr_block]
}

run "reject_unrestricted_authorization" {
  command = plan

  variables {
    authorization_cidrs = { all = "0.0.0.0/0" }
  }

  expect_failures = [var.authorization_cidrs]
}

run "reject_empty_security_groups" {
  command = plan

  variables {
    security_group_ids = []
  }

  expect_failures = [var.security_group_ids]
}

run "reject_duplicate_subnets" {
  command = plan

  variables {
    subnet_ids = { a = "subnet-0123456789abcdef0", b = "subnet-0123456789abcdef0" }
  }

  expect_failures = [var.subnet_ids]
}

run "reject_invalid_dns" {
  command = plan

  variables {
    dns_servers = ["not-an-ip"]
  }

  expect_failures = [var.dns_servers]
}
