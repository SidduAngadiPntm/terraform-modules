# AWS Lambda Python function

Creates a ZIP-based Lambda function, execution role, and CloudWatch log group.
The default managed runtime is `python3.15`, the latest supported Python
runtime in the [AWS runtime table](https://docs.aws.amazon.com/lambda/latest/dg/lambda-runtimes.html)
when this module was written. It is intentionally pinned, not automatically
upgraded: change `runtime` only after testing your code and dependencies.
Availability may vary by AWS Region.

Build a ZIP containing the handler and all dependencies before running
Terraform. The handler and any native dependencies must support the chosen
Python version, Amazon Linux, and architecture. For example:

```hcl
module "database_bootstrap" {
  source = "./aws-lambda-service"

  function_name = "mudra-dev-database-bootstrap"
  filename      = "${path.root}/dist/bootstrap.zip"
  handler       = "bootstrap.lambda_handler"
  timeout       = 900
  memory_size   = 512
  vpc_config = {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [var.lambda_security_group_id]
  }
  secret_arns = [var.database_secret_arn]
  environment_variables = {
    DATABASE_SECRET_ARN = var.database_secret_arn
  }
}
```

Changing the local ZIP changes its hash and causes a code update. Terraform
must be able to read the ZIP during planning. This module does not build the
package, create triggers, invoke the function, or implement database
initialization or migrations.

VPC configuration is optional. For a private database, supply subnets and a
security group with appropriate outbound rules, and allow that group on the
database port. Routes, network ACLs, DNS, and the database must also permit
the connection. A VPC-attached Lambda does not gain internet access merely
by using a public subnet; use appropriate NAT or VPC endpoints for services
such as Secrets Manager. The module attaches AWS's
`AWSLambdaVPCAccessExecutionRole` for VPC functions. Its EC2 network-interface
permissions are also available to the function code; apply additional
restrictions where required.

`secret_arns` grants `secretsmanager:GetSecretValue` only to the listed
secrets. The function must retrieve them itself. For customer-managed KMS
keys, grant the execution role `kms:Decrypt` and configure the key policy.
Do not pass passwords, keys, or other secrets in `environment_variables`
or other Terraform variables: they would be stored in state. Store secrets in
Secrets Manager and pass only their ARNs. Protect Terraform state.

## Additional permissions

Use `additional_policy_arns` to attach existing managed policies and
`additional_inline_policies` for JSON IAM policy documents. Both are optional;
neither grants any extra permissions by default. For example, pass these
arguments to the module to allow decrypting with a specific KMS key:

```hcl
additional_policy_arns = {
  tracing = var.tracing_policy_arn
}

additional_inline_policies = {
  decrypt_database_secret = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["kms:Decrypt"]
      Resource = var.database_kms_key_arn
    }]
  })
}
```

Map keys must be known during planning; policy ARNs may come from resources
created in the same apply. The inline policy keys are IAM policy names.
Use narrowly scoped actions and resources, and do not attach the same managed
policy already attached by this module. The Terraform identity needs
permission to attach or put the supplied policies. KMS key policies and any
other applicable resource policies must also authorize access.

Review logging, retention, access, limits and costs before deployment.
The Terraform identity must be able to create and pass the execution role.
If the named CloudWatch log group already exists, import it before applying.
