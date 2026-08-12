## -----------------------------------------------------------------------------
## Management environment: AWS Organizations + org-wide SCP guardrails.
##
## Deploy this ONCE, in the Organizations management (payer) account, before
## dev/prod member-account environments exist. High blast radius by nature
## (a bad SCP can lock every account out of a service at once) -- this
## environment's GitHub Environment gate should always require manual
## review, never auto-apply. See .github/workflows/deploy.yml.
## -----------------------------------------------------------------------------

locals {
  tags = merge(var.tags, {
    Environment = "management"
    ManagedBy   = "terraform"
    CostCenter  = var.cost_center
    Project     = "aws-landing-zone-foundation"
  })
}

module "organization" {
  source = "../../modules/organization"

  organizational_units    = var.organizational_units
  denied_regions           = var.denied_regions
  require_imdsv2           = true
  deny_leave_organization  = true

  tags = local.tags
}
