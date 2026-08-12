variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "deployment_role_arn" {
  description = "IAM role assumed by the CI/CD OIDC identity (or an operator) to deploy this environment. Must run in the Organizations management (payer) account."
  type        = string
}

variable "cost_center" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "organizational_units" {
  type    = list(string)
  default = ["Security", "Infrastructure", "Workloads"]
}

variable "denied_regions" {
  description = "Regions member accounts are denied from using. Example: everything except us-east-1/us-west-2."
  type        = list(string)
  default     = []
}
