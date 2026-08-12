variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "deployment_role_arn" {
  description = "IAM role assumed by the CI/CD OIDC identity in the dev member account."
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
  default = "10.20.0.0/16"
}

variable "azs" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b"]
}
