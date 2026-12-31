# Aurora PostgreSQL Serverless v2

Creates one encrypted Aurora PostgreSQL cluster with one private Serverless v2
writer. Call the module separately with a unique name and separate Terraform
state or workspace for each environment. A single instance does not provide
automatic instance failover to a reader. Aurora, backups and Secrets Manager
incur AWS charges.

```hcl
module "database" {
  source = "./aws-postgress-aurora-db"

  name                      = "mudra-dev"
  vpc_id                    = var.vpc_id
  subnet_ids                = var.private_subnet_ids
  engine_version            = var.aurora_postgres_version
  database_name             = "django_webapp"
  master_username           = "dbadmin"
  final_snapshot_identifier = "mudra-dev-final-20261226"

  tags = { Environment = "dev" }
}
```

Provide at least two private subnets in distinct Availability Zones in the
same VPC. The database security group has no ingress rules by default. Configure
an explicit TCP 5432 ingress rule for the approved client security groups
separately; client egress, routes and network ACLs must also permit database
connections. The DB instance is not publicly accessible.

Choose an Aurora PostgreSQL engine version and ACU range supported by Aurora
Serverless v2 in the target region. The default range is 0.5 to 2 ACUs, with
no automatic pause. See [AWS version availability](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-serverless-v2.requirements.html)
before deployment. The parameter group enforces TLS; configure clients to
verify the RDS certificate and hostname.

RDS manages the administrator password in Secrets Manager; the module accepts
no password and outputs only the secret ARN. Provision a separate
least-privilege application user and arrange secure secret injection into
tasks separately; the module does not configure ECS, application credentials,
database migrations, or secret access permissions. Protect Terraform state,
which still contains infrastructure metadata.

Automated backups default to seven days. Deletion protection defaults to
enabled, and deletion requires a final snapshot. Before an intentional
deletion, supply an unused `final_snapshot_identifier` and apply with
`deletion_protection = false`; an existing snapshot with the same identifier
will block deletion. RDS deletion protection protects the cluster, not its
writer instance: Terraform can remove the writer before cluster deletion is
rejected. Review backup, restoration, maintenance, access and cost
requirements for each environment before applying.
