# Architecture Deep-Dive

See the [README](../README.md) for the high-level diagram and quick start.

## Deployment order

1. `terraform/bootstrap` — once per payer account, creates the S3 state
   bucket + DynamoDB lock table this repo's other environments use.
2. `terraform/environments/management` — once, in the Organizations payer
   account. Creates the Organization, OUs, and root-level SCP guardrails.
   Always applied manually (`workflow_dispatch`), never on merge to `main`.
3. `terraform/environments/dev` and `terraform/environments/prod` — once
   each, in their respective member accounts. Creates the VPC and
   account-baseline security services (CloudTrail, Config, GuardDuty, IAM
   password policy) for that account. These DO auto-apply on merge, gated
   by GitHub Environment protection rules.

Downstream workload repos (e.g.
[`bedrock-agent-orchestration`](https://github.com/balakrishnagatla/bedrock-agent-orchestration))
look up this repo's VPC by the `Name` tag and subnets by the `Tier` tag —
apply this repo first in any new account.

## Why hand-write account-baseline instead of wrapping a module

`terraform/modules/vpc` wraps `terraform-aws-modules/vpc/aws` (same
rationale as the EKS/IRSA wrappers in the companion repo — defer
subnet/NAT/route-table wiring to a module that already gets the edge cases
right). `terraform/modules/organization` and
`terraform/modules/account-baseline`, by contrast, use native
`hashicorp/aws` provider resources directly
(`aws_organizations_organization`, `aws_cloudtrail`,
`aws_config_configuration_recorder`, `aws_guardduty_detector`, etc.).

This is deliberate: those resources are small in number, individually
simple, and their correctness depends entirely on account-specific
decisions (which SCPs, which Config rules, what retention) that a
one-size-fits-all community module would just turn into another layer of
input variables to learn. For a handful of straightforward native
resources, wrapping adds indirection without reducing real complexity — the
opposite of the EKS/VPC case, where the underlying AWS API surface (launch
templates, security group wiring, subnet tagging conventions) is large
enough that reinventing it by hand is where the real risk lives.

## What's intentionally out of scope

- **Multi-account vending / account factory** (automatically creating new
  member accounts via AWS Control Tower or Organizations
  `CreateAccount`) — this repo assumes member accounts already exist and
  focuses on what gets deployed *inside* them once they do.
- **IAM Identity Center (SSO) permission sets** — a natural next layer on
  top of the OUs this repo creates, left out to keep the initial scope to
  the guardrails that block real incidents (SCPs, CloudTrail, GuardDuty)
  rather than the full identity/access-management surface.
- **Cross-account CI/CD role trust chains beyond what's shown** — the
  `deploy.yml` workflow assumes one OIDC role per environment/account; a
  real multi-account setup often centralizes this via a shared CI account
  assuming into each target account, which is a landing-zone-specific
  decision left to the adopting org.

## Cost notes

- **NAT Gateways** are the dominant recurring network cost: `dev` uses one
  shared NAT (~$32/mo + data processing); `prod` uses one per AZ (~$96/mo
  + data processing for 3 AZs) for no-single-point-of-failure egress.
- **GuardDuty, Config, CloudTrail** are usage-based (findings volume,
  config items recorded, events logged) — negligible at low account
  activity, the second-largest cost driver at real production traffic.
- **VPC Flow Logs to CloudWatch** cost scales with traffic volume; `dev`
  retains 30 days, `prod` retains 365 (see `flow_logs_retention_days`).
