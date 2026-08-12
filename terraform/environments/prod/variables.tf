variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "deployment_role_arn" {
  description = "IAM role assumed by the CI/CD OIDC identity in the prod member account."
  type        = string
}

variable "cost_center" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "vpc_cidr" {
  type    = string
  default = "10.30.0.0/16"
}

variable "azs" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

variable "kms_key_arn" {
  description = "Customer-managed KMS key ARN for CloudTrail log encryption. Recommended for prod; optional for dev."
  type        = string
  default     = null
}
