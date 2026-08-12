## -----------------------------------------------------------------------------
## Thin wrapper around the community-standard terraform-aws-modules/vpc/aws
## module -- same rationale as the eks/irsa modules in the
## bedrock-agent-orchestration companion repo: defer subnet/route-table/NAT
## wiring to a module that already gets the edge cases right, and keep this
## org's conventions (flow logs, tagging, NAT topology per environment) in
## one reviewable wrapper.
## -----------------------------------------------------------------------------

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.13"

  name = var.name
  cidr = var.cidr

  azs             = var.azs
  private_subnets = var.private_subnets
  public_subnets  = var.public_subnets

  enable_nat_gateway     = true
  single_nat_gateway     = var.single_nat_gateway
  one_nat_gateway_per_az = var.one_nat_gateway_per_az

  enable_dns_hostnames = true
  enable_dns_support   = true

  # Every subnet a private-cluster/workload lands in downstream (e.g. the
  # bedrock-agent-orchestration EKS module) needs this tag to be
  # auto-discoverable by tag, matching how that repo's environments look up
  # subnets via `data "aws_subnets"`.
  private_subnet_tags = merge(var.tags, {
    Tier = "private"
  })
  public_subnet_tags = merge(var.tags, {
    Tier = "public"
  })

  enable_flow_log                     = var.flow_logs_retention_days > 0
  create_flow_log_cloudwatch_log_group = var.flow_logs_retention_days > 0
  create_flow_log_cloudwatch_iam_role  = var.flow_logs_retention_days > 0
  flow_log_cloudwatch_log_group_retention_in_days = var.flow_logs_retention_days > 0 ? var.flow_logs_retention_days : null
  flow_log_traffic_type                = "ALL"

  tags = var.tags
}
