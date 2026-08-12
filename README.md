# AWS Multi-Account Landing Zone Foundation

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.7-844FBA?logo=terraform&logoColor=white)](https://www.terraform.io/)
[![AWS](https://img.shields.io/badge/AWS-Organizations%20%7C%20VPC%20%7C%20GuardDuty-FF9900?logo=amazonaws&logoColor=white)](https://aws.amazon.com/organizations/)
[![CI](https://img.shields.io/github/actions/workflow/status/balakrishnagatla/aws-landing-zone-foundation/deploy.yml?branch=main&label=CI)](../../actions/workflows/deploy.yml)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![OIDC](https://img.shields.io/badge/AWS%20Auth-OIDC%20%2F%20zero%20static%20creds-2E7D32)](#security--zero-trust-iam)

Production-pattern Infrastructure-as-Code for the foundational layer every
other AWS workload sits on top of: an **Organization** with guardrail
SCPs, per-account **networking** (VPC, subnets, NAT), and per-account
**security baseline** services (CloudTrail, Config, GuardDuty, IAM
password policy). This is the layer that
[`bedrock-agent-orchestration`](https://github.com/balakrishnagatla/bedrock-agent-orchestration)'s
README explicitly assumes already exists — deploy this repo first, then
that one.

## Table of contents

- [Architecture](#architecture)
- [Key features & design decisions](#key-features--design-decisions)
- [Repository layout](#repository-layout)
- [Prerequisites](#prerequisites)
- [Quick start](#quick-start)
- [CI/CD pipeline](#cicd-pipeline)
- [Security & zero-trust IAM](#security--zero-trust-iam)
- [Cost & cleanup](#cost--cleanup)
- [Related reference architectures](#related-reference-architectures)
- [Disclaimer](#disclaimer)

## Architecture

```mermaid
flowchart TB
    subgraph MGMT["Management Account (payer)"]
        ORG["AWS Organization"]
        SCP1["SCP: deny leave-org"]
        SCP2["SCP: require IMDSv2"]
        SCP3["SCP: region restriction"]
        OU1["OU: Security"]
        OU2["OU: Infrastructure"]
        OU3["OU: Workloads"]
        ORG --> SCP1 & SCP2 & SCP3
        ORG --> OU1 & OU2 & OU3
    end

    subgraph DEV["Dev Member Account"]
        direction TB
        VPCD["VPC — 2 AZs\nsingle shared NAT"]
        CTD["CloudTrail"]
        CFD["AWS Config"]
        GDD["GuardDuty"]
    end

    subgraph PROD["Prod Member Account"]
        direction TB
        VPCP["VPC — 3 AZs\nNAT per AZ"]
        CTP["CloudTrail"]
        CFP["AWS Config"]
        GDP["GuardDuty"]
    end

    subgraph Downstream["Downstream workload repos"]
        BAO["bedrock-agent-orchestration\n(looks up VPC by tag)"]
    end

    OU2 -.governs.-> DEV
    OU2 -.governs.-> PROD
    VPCP -->|"subnets tagged Tier=private,\ndiscovered via data source"| BAO

    classDef aws fill:#FF9900,stroke:#232F3E,color:#232F3E;
    classDef gov fill:#8C4FFF,stroke:#232F3E,color:#fff;
    class ORG,VPCD,VPCP,CTD,CFD,GDD,CTP,CFP,GDP aws;
    class SCP1,SCP2,SCP3,OU1,OU2,OU3 gov;
```

**Deployment order:** `bootstrap` (state backend) → `management` (org +
SCPs, manual apply only) → `dev` / `prod` (VPC + account baseline,
auto-apply on merge). Full rationale and cost breakdown:
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Key features & design decisions

**Wrap the community VPC module; hand-write the account guardrails.** The
VPC/subnet/NAT layer (`terraform/modules/vpc`) wraps
[`terraform-aws-modules/vpc/aws`](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws/latest)
— the same rationale as the EKS/IRSA wrappers in the companion
`bedrock-agent-orchestration` repo. The Organizations/SCP and
account-baseline layers use native `hashicorp/aws` resources directly,
because their correctness depends entirely on account-specific policy
decisions a generic module would just turn into more input variables to
learn — see the full reasoning in
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md#why-hand-write-account-baseline-instead-of-wrapping-a-module).

**Guardrails that block real incidents, not paperwork.** Three root-level
SCPs ship by default: deny `organizations:LeaveOrganization` (prevents
account isolation), deny EC2 launches without IMDSv2 (blocks the
metadata-service SSRF class of vulnerability), and an optional
region allow/deny-list. Every member account gets CloudTrail (multi-region,
log-file-validated), AWS Config (with rules for public S3, IAM password
policy, and open SSH), and GuardDuty — on by default, not opt-in.

**Environment-appropriate network topology.** `dev` uses 2 AZs and a
single shared NAT Gateway (cheap, fine for iteration). `prod` uses 3 AZs
with one NAT Gateway per AZ (no single point of failure for egress
traffic). Same module, different composition — see
`terraform/environments/`.

**Manual-only apply for the highest-blast-radius change.** The
`management` environment (Organization + SCPs) can *only* be applied via
an explicit `workflow_dispatch` — never automatically on merge to `main`.
A bad SCP can lock every member account out of a service simultaneously;
that risk doesn't belong on an auto-merge path. `dev`/`prod` do auto-apply,
gated by GitHub Environment protection rules.

**Downstream-consumable by design.** Subnets are tagged `Tier =
private`/`public` specifically so workload repos can discover them via
`data "aws_subnets"` filtered by tag, without needing hardcoded IDs passed
between repos — exactly how `bedrock-agent-orchestration`'s `prod`
environment finds its VPC.

**Remote state locking + dynamic tagging** — same conventions as the
companion repo: S3 + DynamoDB (`terraform/bootstrap`), and every
environment merges `Environment`/`ManagedBy`/`CostCenter`/`Project` into
`default_tags` so nothing gets created untagged.

## Repository layout

```text
.
├── .github/workflows/deploy.yml   # PR validate + management/dev/prod apply, OIDC auth
├── .tflint.hcl, .checkov.yaml      # Lint / security-scan configuration
├── docs/ARCHITECTURE.md            # Deployment order, design rationale, cost notes
└── terraform/
    ├── bootstrap/                  # One-time: S3 state bucket + DynamoDB lock table
    ├── modules/
    │   ├── organization/           # AWS Organizations, OUs, root-level SCPs
    │   ├── vpc/                    # Wraps terraform-aws-modules/vpc/aws
    │   └── account-baseline/       # CloudTrail, Config, GuardDuty, IAM password policy
    └── environments/
        ├── management/             # Org + SCPs (payer account, manual apply only)
        ├── dev/                    # VPC (2 AZ, single NAT) + account baseline
        └── prod/                   # VPC (3 AZ, NAT per AZ) + account baseline
```

## Prerequisites

| Tool | Version | Purpose |
|---|---|---|
| [Terraform](https://developer.hashicorp.com/terraform/downloads) or [OpenTofu](https://opentofu.org/) | >= 1.7 | Provisioning |
| [AWS CLI](https://aws.amazon.com/cli/) | v2 | Auth / debugging |
| [tflint](https://github.com/terraform-linters/tflint) | >= 0.53 | Lint (matches CI) |
| [checkov](https://www.checkov.io/) | >= 3.2 | Security scan (matches CI) |

You'll also need: an AWS Organizations management (payer) account, at
least one member account per environment you deploy (`dev`/`prod`), and
the state backend from `terraform/bootstrap` applied once per account that
runs Terraform (management, dev, prod each maintain their own state).

## Quick start

```bash
# 1. One-time, in the management (payer) account: create the state backend.
cd terraform/bootstrap
terraform init
terraform apply -var="state_bucket_name=acme-terraform-state-mgmt"
cd -

# 2. Deploy the Organization + guardrail SCPs (management account).
cd terraform/environments/management
cp terraform.tfvars.example terraform.tfvars   # edit: deployment_role_arn, cost_center
terraform init \
  -backend-config="bucket=acme-terraform-state-mgmt" \
  -backend-config="key=aws-landing-zone-foundation/management/terraform.tfstate" \
  -backend-config="region=us-east-1" \
  -backend-config="dynamodb_table=terraform-state-locks"
terraform plan -out=tfplan.binary
terraform apply tfplan.binary
cd -

# 3. Repeat the bootstrap step in each member account, then deploy that
#    account's VPC + baseline (example: dev).
cd terraform/environments/dev
cp terraform.tfvars.example terraform.tfvars   # edit: deployment_role_arn, cost_center
terraform init \
  -backend-config="bucket=acme-terraform-state-dev" \
  -backend-config="key=aws-landing-zone-foundation/dev/terraform.tfstate" \
  -backend-config="region=us-east-1" \
  -backend-config="dynamodb_table=terraform-state-locks"
terraform plan -out=tfplan.binary
terraform apply tfplan.binary
```

Repeat step 3 for `prod` with its own account/state bucket.

## CI/CD pipeline

`.github/workflows/deploy.yml` runs three job types:

- **`validate`** (every PR touching `terraform/`): `terraform fmt -check`,
  `tflint`, `checkov`, `tfsec`, `terraform plan` — matrixed across
  `management`, `dev`, and `prod`, plan posted as a PR comment. Uses a
  read-only, plan-only OIDC role.
- **`apply`** (push to `main`, or `workflow_dispatch` targeting `dev`/`prod`):
  auto-applies `dev` and `prod`, gated by GitHub Environment protection
  rules (configure required reviewers on `prod`).
- **`apply-management`** (`workflow_dispatch` targeting `management`
  *only* — never triggered by a push): applies the Organization/SCP
  changes. Deliberately excluded from the auto-apply-on-merge path given
  its blast radius.

Every job starts with a "verify required secrets are configured" step that
fails loudly and immediately if the expected `AWS_*_ROLE_ARN_*` /
`TF_STATE_BUCKET_*` secrets aren't set — rather than silently no-op'ing
through a green checkmark, which is far more dangerous in a repo whose
`management` environment can affect every other account at once.

## Security & zero-trust IAM

- **No static AWS credentials anywhere** — CI/CD authenticates via GitHub
  OIDC federation, scoped to one role per environment/account.
- **Guardrails on by default**: deny-leave-organization, require-IMDSv2,
  and (optionally) region restriction SCPs at the Organization root —
  every member account inherits them, no opt-in required.
- **Encryption at rest**: CloudTrail and Config log buckets support a
  customer-managed KMS key (`kms_key_arn`); S3 public access is blocked at
  the bucket level everywhere.
- **Auditability**: multi-region CloudTrail with log-file validation in
  every account from day one, plus AWS Config recording every supported
  resource type for point-in-time compliance queries.
- **Least-privilege by construction**: the Config service role
  (`aws_iam_role.config`) can only write to its own account's Config S3
  prefix — never a wildcard resource.

## Cost & cleanup

```bash
# Per member account, in reverse order of the quick start:
cd terraform/environments/dev   # or prod
terraform destroy

# Only after every member account using it is destroyed, and only if
# you're decommissioning the whole landing zone:
cd ../../management
terraform destroy   # WARNING: removes org-wide SCPs from every account at once

cd ../../bootstrap
terraform destroy
```

See [`docs/ARCHITECTURE.md#cost-notes`](docs/ARCHITECTURE.md#cost-notes)
for what drives spend — NAT Gateways are the dominant fixed network cost;
GuardDuty/Config/CloudTrail are usage-based and negligible at low
activity.

## Related reference architectures

- [`aws-samples/aws-startup-landing-zone-terraform-example`](https://github.com/aws-samples/aws-startup-landing-zone-terraform-example) — AWS's own reference pattern for this exact layer; this repo is a from-scratch reference following similar principles, not a fork.
- [`MitocGroup/terraform-aws-landing-zone`](https://github.com/MitocGroup/terraform-aws-landing-zone) — a popular open-source alternative for multi-account Organizations/IAM baselining, worth comparing design tradeoffs against.
- [`terraform-aws-modules/terraform-aws-eks`](https://github.com/terraform-aws-modules/terraform-aws-eks) and [`aws-ia/terraform-aws-eks-blueprints`](https://github.com/aws-ia/terraform-aws-eks-blueprints) — the cluster-platform layer that typically sits on top of the VPC this repo provisions.
- [`bedrock-agent-orchestration`](https://github.com/balakrishnagatla/bedrock-agent-orchestration) — the workload-layer companion repo that consumes this one's VPC and subnets.

## Disclaimer

Note: This repository contains open-source platform architecture patterns
and modular IaC code maintained for portfolio and reference purposes.
Module versions, SCP content, and default values should be reviewed
against your own organization's security and compliance requirements
before any production use.
