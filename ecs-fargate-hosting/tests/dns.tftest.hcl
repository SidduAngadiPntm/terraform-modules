mock_provider "aws" {
  mock_data "aws_region" {
    defaults = {
      region = "eu-west-2"
      name   = "eu-west-2"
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

  mock_data "aws_lb_listener" {
    defaults = {
      load_balancer_arn = "arn:aws:elasticloadbalancing:eu-west-2:123456789012:loadbalancer/app/test/1234567890123456"
    }
  }

  mock_data "aws_lb" {
    defaults = {
      dns_name = "example.elb.amazonaws.com"
      zone_id  = "ZALB"
    }
  }
}

variables {
  service_name          = "test"
  cluster_arn           = "arn:aws:ecs:eu-west-2:123456789012:cluster/test"
  image_uri             = "123456789012.dkr.ecr.eu-west-2.amazonaws.com/test:1"
  vpc_id                = "vpc-12345678"
  subnet_ids            = ["subnet-12345678"]
  alb_security_group_id = "sg-12345678"
  alb = {
    listener_arn = "arn:aws:elasticloadbalancing:eu-west-2:123456789012:listener/app/test/1234567890123456/1234567890123456"
    host_header  = "dev.example.com"
    priority     = 101
  }
}

run "dns_disabled_by_default" {
  command = plan

  assert {
    condition     = length(aws_route53_record.service) == 0
    error_message = "DNS must not be managed unless a hosted zone is supplied."
  }
}

run "dns_alias_for_listener" {
  command = plan

  variables {
    route53_zone_id = "ZHOSTED"
  }

  assert {
    condition = (
      aws_route53_record.service[0].name == "dev.example.com" &&
      aws_route53_record.service[0].zone_id == "ZHOSTED" &&
      aws_route53_record.service[0].type == "A" &&
      aws_route53_record.service[0].alias[0].name == "example.elb.amazonaws.com" &&
      aws_route53_record.service[0].alias[0].zone_id == "ZALB"
    )
    error_message = "DNS must alias the configured hostname to the listener's load balancer."
  }
}

run "dns_requires_alb" {
  command = plan

  variables {
    route53_zone_id = "ZHOSTED"
    alb             = null
  }

  expect_failures = [aws_security_group.service]
}
