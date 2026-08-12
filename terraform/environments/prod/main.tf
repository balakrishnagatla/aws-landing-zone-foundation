## -----------------------------------------------------------------------------
## Prod member-account environment: VPC + account-baseline security services.
##
## 3 AZs and one NAT Gateway per AZ (no single point of failure) versus dev's
## 2 AZs / single shared NAT. This is the network+account foundation the
## bedrock-agent-orchestration repo's `prod` environment looks up by VPC name
## tag (`data "aws_vpc"` / `data "aws_subnets"` filtered on the `Tier`
## subnet tag this module sets) -- deploy this repo first, then that one.
## -----------------------------------------------------------------------------

locals {
  environment = "prod"

  tags = merge(var.tags, {
    Environment = local.environment
    ManagedBy   = "terraform"
    CostCenter  = var.cost_center
    Project     = "aws-landing-zone-foundation"
  })
}

module "vpc" {
  source = "../../modules/vpc"

  name = "platform-vpc-${local.environment}"
  cidr = var.vpc_cidr
  azs  = var.azs

  private_subnets = [for i, az in var.azs : cidrsubnet(var.vpc_cidr, 4, i)]
  public_subnets  = [for i, az in var.azs : cidrsubnet(var.vpc_cidr, 4, i + 8)]

  single_nat_gateway     = false
  one_nat_gateway_per_az = true

  flow_logs_retention_days = 365

  tags = local.tags
}

module "account_baseline" {
  source = "../../modules/account-baseline"

  account_name                  = local.environment
  enable_cloudtrail              = true
  cloudtrail_log_retention_days  = 2555 # 7 years -- typical compliance retention floor
  enable_config                   = true
  enable_guardduty                 = true
  kms_key_arn                    = var.kms_key_arn

  tags = local.tags
}
