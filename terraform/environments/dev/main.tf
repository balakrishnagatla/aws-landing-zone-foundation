## -----------------------------------------------------------------------------
## Dev member-account environment: VPC + account-baseline security services.
##
## Cost-conscious sizing versus prod: 2 AZs instead of 3, a single shared NAT
## Gateway instead of one-per-AZ. This is the network+account foundation that
## a workload repo like bedrock-agent-orchestration's `dev` environment
## assumes already exists (its EKS/agent resources aren't deployed in dev
## anyway -- see that repo's environments/dev/main.tf).
## -----------------------------------------------------------------------------

locals {
  environment = "dev"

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

  single_nat_gateway     = true
  one_nat_gateway_per_az = false

  flow_logs_retention_days = 30

  tags = local.tags
}

module "account_baseline" {
  source = "../../modules/account-baseline"

  account_name                  = local.environment
  enable_cloudtrail              = true
  cloudtrail_log_retention_days  = 90
  enable_config                   = true
  enable_guardduty                 = true

  tags = local.tags
}
