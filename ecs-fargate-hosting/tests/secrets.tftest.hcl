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
}

variables {
  service_name = "test"
  cluster_arn  = "arn:aws:ecs:eu-west-2:123456789012:cluster/test"
  image_uri    = "123456789012.dkr.ecr.eu-west-2.amazonaws.com/test:1"
  vpc_id       = "vpc-12345678"
  subnet_ids   = ["subnet-12345678"]
}

run "no_secrets_by_default" {
  command = plan

  assert {
    condition = (
      length(aws_iam_role_policy.execution_secrets) == 0 &&
      length(jsondecode(aws_ecs_task_definition.service.container_definitions)[0].secrets) == 0
    )
    error_message = "No secret policy or ECS secret references should be created by default."
  }
}

run "secrets_reference_and_scoped_policy" {
  command = plan

  variables {
    secrets = {
      POSTGRES_PASSWORD = {
        secret_arn = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example"
        value_from = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example:password::"
      }
    }
  }

  assert {
    condition = (
      jsondecode(aws_ecs_task_definition.service.container_definitions)[0].secrets[0].name == "POSTGRES_PASSWORD" &&
      jsondecode(aws_ecs_task_definition.service.container_definitions)[0].secrets[0].valueFrom == "arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example:password::" &&
      jsondecode(aws_iam_role_policy.execution_secrets[0].policy).Statement[0].Action == ["secretsmanager:GetSecretValue"] &&
      jsondecode(aws_iam_role_policy.execution_secrets[0].policy).Statement[0].Resource == ["arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example"]
    )
    error_message = "ECS must reference the secret JSON key and IAM must grant access only to the base secret ARN."
  }
}

run "reject_duplicate_environment_name" {
  command = plan

  variables {
    environment = { POSTGRES_PASSWORD = "not-a-secret" }
    secrets = {
      POSTGRES_PASSWORD = {
        secret_arn = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example"
        value_from = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example:password::"
      }
    }
  }

  expect_failures = [aws_ecs_task_definition.service]
}

run "multiple_secret_references" {
  command = plan

  variables {
    secrets = {
      POSTGRES_PASSWORD = {
        secret_arn = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example"
        value_from = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example:password::"
      }
      MUDRA_ADMIN_INITIAL_PASSWORD = {
        secret_arn = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:admin-example"
        value_from = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:admin-example"
      }
    }
  }

  assert {
    condition = (
      length(jsondecode(aws_ecs_task_definition.service.container_definitions)[0].secrets) == 2 &&
      toset(jsondecode(aws_iam_role_policy.execution_secrets[0].policy).Statement[0].Resource) == toset([
        "arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example",
        "arn:aws:secretsmanager:eu-west-2:123456789012:secret:admin-example"
      ])
    )
    error_message = "Both ECS secrets must be readable by the execution role."
  }
}

run "reject_mismatched_secret_reference" {
  command = plan

  variables {
    secrets = {
      POSTGRES_PASSWORD = {
        secret_arn = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:db-example"
        value_from = "arn:aws:secretsmanager:eu-west-2:123456789012:secret:other"
      }
    }
  }

  expect_failures = [var.secrets]
}
