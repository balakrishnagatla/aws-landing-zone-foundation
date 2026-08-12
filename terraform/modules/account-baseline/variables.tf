variable "account_name" {
  description = "Short name for this account (e.g. dev, prod) -- used to namespace resources."
  type        = string
}

variable "enable_cloudtrail" {
  type    = bool
  default = true
}

variable "cloudtrail_log_retention_days" {
  type    = number
  default = 365
}

variable "enable_config" {
  type    = bool
  default = true
}

variable "enable_guardduty" {
  type    = bool
  default = true
}

variable "iam_password_policy" {
  description = "Account-level IAM password policy. Ignored where the account uses IAM Identity Center / federated SSO exclusively (no IAM users), but kept as defense-in-depth."
  type = object({
    minimum_password_length        = optional(number, 14)
    require_lowercase_characters   = optional(bool, true)
    require_uppercase_characters   = optional(bool, true)
    require_numbers                = optional(bool, true)
    require_symbols                = optional(bool, true)
    max_password_age               = optional(number, 90)
    password_reuse_prevention      = optional(number, 24)
  })
  default = {}
}

variable "kms_key_arn" {
  description = "Optional customer-managed KMS key ARN for CloudTrail log encryption. Null uses S3-managed (SSE-S3) encryption."
  type        = string
  default     = null
}

variable "tags" {
  type    = map(string)
  default = {}
}
