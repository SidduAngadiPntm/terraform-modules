mock_provider "aws" {}

override_data {
  target = data.aws_partition.current
  values = { partition = "aws" }
}

variables {
  function_name = "test-function"
  filename      = "./main.tf"
}

run "default_function" {
  command = plan

  assert {
    condition     = aws_lambda_function.this.runtime == "python3.15" && aws_lambda_function.this.handler == "lambda_function.lambda_handler"
    error_message = "The default function must use the current pinned Python runtime and handler."
  }

  assert {
    condition     = length(aws_lambda_function.this.vpc_config) == 0 && length(aws_iam_role_policy_attachment.vpc) == 0 && length(aws_iam_role_policy.secrets) == 0
    error_message = "The default function must not have VPC or secret access."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.additional) == 0 && length(aws_iam_role_policy.additional) == 0
    error_message = "The default function must not attach additional permissions."
  }
}

run "additional_permissions" {
  command = plan

  variables {
    additional_policy_arns = {
      tracing = "arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess"
    }
    additional_inline_policies = {
      decrypt = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect   = "Allow"
          Action   = ["kms:Decrypt"]
          Resource = "arn:aws:kms:eu-west-2:123456789012:key/example"
        }]
      })
    }
  }

  assert {
    condition     = aws_iam_role_policy_attachment.additional["tracing"].policy_arn == var.additional_policy_arns.tracing
    error_message = "The supplied managed policy must be attached to the function role."
  }

  assert {
    condition     = aws_iam_role_policy.additional["decrypt"].name == "decrypt" && jsondecode(aws_iam_role_policy.additional["decrypt"].policy).Statement[0].Resource == "arn:aws:kms:eu-west-2:123456789012:key/example"
    error_message = "The supplied inline policy must retain its name and resource restriction."
  }
}

run "reject_invalid_inline_policy" {
  command = plan

  variables {
    additional_inline_policies = { invalid = "not json" }
  }

  expect_failures = [var.additional_inline_policies]
}

run "private_function_with_secret" {
  command = plan

  variables {
    runtime = "python3.14"
    vpc_config = {
      subnet_ids         = ["subnet-123", "subnet-456"]
      security_group_ids = ["sg-123"]
    }
    secret_arns = ["arn:aws:secretsmanager:eu-west-2:123456789012:secret:example-abcdef"]
  }

  assert {
    condition     = aws_lambda_function.this.runtime == "python3.14" && length(aws_lambda_function.this.vpc_config) == 1 && length(aws_iam_role_policy_attachment.vpc) == 1
    error_message = "A VPC function must use the selected runtime, networking, and VPC role policy."
  }

  assert {
    condition     = toset(jsondecode(aws_iam_role_policy.secrets[0].policy).Statement[0].Resource) == var.secret_arns
    error_message = "Secret access must be limited to the requested ARN."
  }
}

run "reject_incomplete_vpc" {
  command = plan

  variables {
    vpc_config = {
      subnet_ids         = ["subnet-123"]
      security_group_ids = []
    }
  }

  expect_failures = [var.vpc_config]
}

run "reject_wildcard_secret" {
  command = plan

  variables {
    secret_arns = ["arn:aws:secretsmanager:eu-west-2:123456789012:secret:*"]
  }

  expect_failures = [var.secret_arns]
}
