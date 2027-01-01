# AWS Client VPN

Creates an IPv4 AWS Client VPN endpoint using **mutual certificate
authentication only**, target subnet associations, explicit network
authorization rules, and CloudWatch connection logs. Split tunneling is
enabled: the endpoint does not route all laptop internet traffic through AWS.
The module does not create certificates, keys, security groups, extra routes,
or AWS resources until a caller applies it.

## Prerequisites

- Import a suitable server certificate and its private key into ACM in the
  same Region as the endpoint. Supply the ACM ARN that identifies the client
  certificate's issuing CA. When server and client certificates share a CA,
  AWS permits using the server certificate ARN for both. See
  [AWS mutual authentication](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/mutual.html).
  Client VPN supports RSA 1024- and 2048-bit certificates; use 2048-bit keys.
  Client certificates must include a subject CN. https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/client-auth-mutual-enable.html
- Issue a separate client certificate and private key for each device. Keep
  private keys outside Terraform, its state, Git, and logs. Securely transfer
  the client key to the Mac. Plan certificate renewal and
  [client certificate revocation](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/cvpn-working-certificates.html).
- Choose a canonical client IPv4 CIDR between `/12` and `/22` that does not
  overlap the VPC, associated routes, or networks on the Mac. AWS does not
  allow changing it after creating the endpoint.
- Supply existing security groups in the same VPC. Their egress and the
  destination resources' ingress must permit the intended traffic. For IPv4,
  Client VPN translates the client source to a VPN network interface IP;
  for same-VPC resources, reference the VPN security group at the destination
  rather than assuming the client CIDR is the source.
- Each target subnet must be in the VPC, have a CIDR of `/27` or larger and
  at least 20 available addresses. Use different Availability Zones for
  multiple subnets; two provide availability-zone redundancy.
- Run below command

```cd /Users/Siddu/Documents/D_O_C_S/SourceCode/pinnatum/enterprise/easy-rsa/easyrsa3/pki

aws acm import-certificate \
  --region eu-west-2 \
  --certificate-arn arn:aws:acm:eu-west-2:475011139296:certificate/52939d7d-2d4a-4028-8d30-d464abfa7390 \
  --certificate fileb://issued/server.crt \
  --private-key fileb://private/server.key \
  --certificate-chain fileb://ca.crt
  ```

## Example: private PostgreSQL

This example assumes the caller's root is next to both module directories,
and an existing database security group. Replace the values with your own:

```hcl
module "vpn_security_group" {
  source = "./aws-security-group"

  name   = "mudra-client-vpn"
  vpc_id = var.vpc_id
  egress_rules = {
    database = ["tcp", "5432", "5432", var.database_security_group_id]
  }
}

module "database_vpn_access" {
  source = "./aws-security-group"

  create_security_group      = false
  existing_security_group_id = var.database_security_group_id
  ingress_rules = {
    client_vpn = ["tcp", "5432", "5432", module.vpn_security_group.security_group_id]
  }
}

module "client_vpn" {
  source = "./aws-client-vpn"

  name                   = "mudra-client-vpn"
  vpc_id                 = var.vpc_id
  subnet_ids             = { az_a = var.private_subnet_a, az_b = var.private_subnet_b }
  security_group_ids     = [module.vpn_security_group.security_group_id]
  client_cidr_block      = "172.20.0.0/22"
  server_certificate_arn = var.server_certificate_arn
  client_certificate_arn = var.client_certificate_arn
  authorization_cidrs    = { vpc = "10.10.0.0/16" }
  dns_servers            = ["10.10.0.2"]

  tags = { Environment = "dev" }
}

output "vpn_endpoint_id" {
  value = module.client_vpn.endpoint_id
}
```

Check that the example CIDRs and DNS server fit your VPC and do not overlap
the client's LAN. Enable VPC DNS support and hostnames if using the VPC
resolver; the configured DNS servers must be reachable and authorized. With
custom DNS, allow its required traffic through the security groups and
network ACLs as well. The example database rule authorizes all valid VPN
client certificates to reach PostgreSQL; it does not identify individual
users. Avoid managing the same security group rules in multiple places or
mixing standalone rules with inline-managed rules.

AWS automatically adds the associated VPC route to the Client VPN route
table. This module adds no routes for peered VPCs, on-premises networks or
internet access. Such destinations require separate routes for **every**
associated subnet, network routes, authorization, security-group rules and
network ACLs. Adding VPN routes resets established split-tunnel sessions.
Authorization CIDRs in this module cannot include `0.0.0.0/0`.

Certificate-only authentication has no user groups or MFA: every valid
certificate issued by the trusted CA receives every configured authorization
rule. Restrict access using destination CIDRs and security groups, and revoke
lost or compromised client certificates. CloudWatch connection logs contain
connection metadata and are retained for 30 days by default.

## Connect from a Mac

1. Apply the caller's Terraform configuration and wait for the endpoint and
   associations to become available. Client VPN endpoint associations,
   connected clients and CloudWatch logs incur AWS charges.
2. Export the profile using the endpoint ID and correct AWS Region:

   ```sh
  export YOUR_ENDPOINT_ID="cvpn-endpoint-066fc2103198a3bf2"

   aws ec2 export-client-vpn-client-configuration \
     --client-vpn-endpoint-id ${YOUR_ENDPOINT_ID} \
     --region eu-west-2 --output text > client.ovpn
   chmod 600 client.ovpn
   ```

3. Add the client certificate and private-key file paths to the profile, or
   embed them as described in
   [AWS's client certificate instructions](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/add-config-file-cert-key.html).
   Protect the private key and any profile that contains it; never commit them.
4. Install the [AWS VPN Client for macOS](https://docs.aws.amazon.com/vpn/latest/clientvpn-user/connect-aws-client-vpn-connect.html),
   import the profile, and connect. Use the private Aurora writer hostname and
   PostgreSQL TLS verification after connecting; the VPN does not replace
   database authentication or TLS.

This module does not attach itself to the landing-zone configuration or change
the database security group unless the caller explicitly configures those
resources.
