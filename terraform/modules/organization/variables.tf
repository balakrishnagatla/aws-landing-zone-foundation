variable "organizational_units" {
  description = "Top-level OU names to create directly under the Organization root (e.g. Security, Infrastructure, Workloads)."
  type        = list(string)
  default     = ["Security", "Infrastructure", "Workloads"]
}

variable "feature_set" {
  description = "AWS Organizations feature set: ALL (required for SCPs) or CONSOLIDATED_BILLING."
  type        = string
  default     = "ALL"

  validation {
    condition     = contains(["ALL", "CONSOLIDATED_BILLING"], var.feature_set)
    error_message = "feature_set must be ALL or CONSOLIDATED_BILLING."
  }
}

variable "enabled_policy_types" {
  description = "Policy types to enable at the Organization root (SERVICE_CONTROL_POLICY requires feature_set = ALL)."
  type        = list(string)
  default     = ["SERVICE_CONTROL_POLICY", "TAG_POLICY"]
}

variable "denied_regions" {
  description = "AWS regions member accounts are denied from using, enforced via SCP. Empty list disables the region-restriction guardrail."
  type        = list(string)
  default     = []
}

variable "allowed_regions" {
  description = "If set (non-empty), member accounts may ONLY operate in these regions -- a stricter allow-list guardrail instead of denied_regions. Leave empty to use denied_regions instead."
  type        = list(string)
  default     = []
}

variable "require_imdsv2" {
  description = "Attach an SCP denying EC2 instance launches that don't enforce IMDSv2 (blocks the metadata-service SSRF class of vulnerability at the account-guardrail level)."
  type        = bool
  default     = true
}

variable "deny_leave_organization" {
  description = "Attach an SCP denying member accounts from leaving the organization -- a standard landing-zone guardrail against accidental/malicious account isolation."
  type        = bool
  default     = true
}

variable "tags" {
  type    = map(string)
  default = {}
}
