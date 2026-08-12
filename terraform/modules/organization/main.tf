## -----------------------------------------------------------------------------
## AWS Organization: this resource is a singleton per payer account. If an
## Organization already exists (the far more common case -- you rarely stand
## one up fresh), import it instead of letting Terraform attempt to create a
## second one:
##   terraform import module.organization.aws_organizations_organization.this <organization-id>
## -----------------------------------------------------------------------------

resource "aws_organizations_organization" "this" {
  feature_set          = var.feature_set
  enabled_policy_types  = var.enabled_policy_types

  aws_service_access_principals = [
    "cloudtrail.amazonaws.com",
    "config.amazonaws.com",
    "guardduty.amazonaws.com",
    "sso.amazonaws.com",
  ]
}

resource "aws_organizations_organizational_unit" "this" {
  for_each = toset(var.organizational_units)

  name      = each.value
  parent_id = aws_organizations_organization.this.roots[0].id

  tags = var.tags
}

## -----------------------------------------------------------------------------
## Guardrail SCPs -- attached at the Organization root so every OU and
## account inherits them. Keep root-level SCPs few and uncontroversial;
## workload-specific restrictions belong on the OU they actually apply to.
## -----------------------------------------------------------------------------

resource "aws_organizations_policy" "deny_leave_organization" {
  count = var.deny_leave_organization ? 1 : 0

  name        = "deny-leave-organization"
  description = "Prevents member accounts from leaving the organization."
  type        = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyLeaveOrganization"
        Effect    = "Deny"
        Action    = ["organizations:LeaveOrganization"]
        Resource  = "*"
      }
    ]
  })

  tags = var.tags
}

resource "aws_organizations_policy_attachment" "deny_leave_organization" {
  count = var.deny_leave_organization ? 1 : 0

  policy_id = aws_organizations_policy.deny_leave_organization[0].id
  target_id = aws_organizations_organization.this.roots[0].id
}

resource "aws_organizations_policy" "require_imdsv2" {
  count = var.require_imdsv2 ? 1 : 0

  name        = "require-imdsv2"
  description = "Denies launching EC2 instances that allow the (SSRF-vulnerable) IMDSv1 metadata endpoint."
  type        = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyRunInstanceWithoutImdsv2"
        Effect    = "Deny"
        Action    = "ec2:RunInstances"
        Resource  = "arn:aws:ec2:*:*:instance/*"
        Condition = {
          StringNotEquals = {
            "ec2:MetadataHttpTokens" = "required"
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_organizations_policy_attachment" "require_imdsv2" {
  count = var.require_imdsv2 ? 1 : 0

  policy_id = aws_organizations_policy.require_imdsv2[0].id
  target_id = aws_organizations_organization.this.roots[0].id
}

locals {
  # Global/always-allowed services that don't have a meaningful region scope
  # -- denying these would break IAM, billing, and Organizations management
  # itself account-wide, regardless of which region restriction is active.
  region_restriction_exempt_actions = [
    "iam:*", "organizations:*", "route53:*", "cloudfront:*",
    "support:*", "budgets:*", "sts:*", "trustedadvisor:*",
  ]
}

# Allow-list variant: accounts may ONLY act in the listed regions.
resource "aws_organizations_policy" "allowed_regions" {
  count = length(var.allowed_regions) > 0 ? 1 : 0

  name        = "allowed-regions"
  description = "Restricts member accounts to an explicit region allow-list."
  type        = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyOutsideAllowedRegions"
        Effect    = "Deny"
        NotAction = local.region_restriction_exempt_actions
        Resource  = "*"
        Condition = {
          StringNotEquals = {
            "aws:RequestedRegion" = var.allowed_regions
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_organizations_policy_attachment" "allowed_regions" {
  count = length(var.allowed_regions) > 0 ? 1 : 0

  policy_id = aws_organizations_policy.allowed_regions[0].id
  target_id = aws_organizations_organization.this.roots[0].id
}

# Deny-list variant: accounts may act anywhere EXCEPT the listed regions.
# Only applied when allowed_regions is not set, to avoid two conflicting
# region SCPs targeting the same root.
resource "aws_organizations_policy" "denied_regions" {
  count = length(var.allowed_regions) == 0 && length(var.denied_regions) > 0 ? 1 : 0

  name        = "denied-regions"
  description = "Denies member accounts from operating in specific AWS regions."
  type        = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenySpecificRegions"
        Effect    = "Deny"
        NotAction = local.region_restriction_exempt_actions
        Resource  = "*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = var.denied_regions
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_organizations_policy_attachment" "denied_regions" {
  count = length(var.allowed_regions) == 0 && length(var.denied_regions) > 0 ? 1 : 0

  policy_id = aws_organizations_policy.denied_regions[0].id
  target_id = aws_organizations_organization.this.roots[0].id
}
