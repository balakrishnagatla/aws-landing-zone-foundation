variable "name" {
  type = string

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9-]{0,62}$", var.name))
    error_message = "name must start with a letter and contain only alphanumerics and hyphens (max 63 chars)."
  }
}

variable "cidr" {
  description = "Primary IPv4 CIDR block for the VPC."
  type        = string

  validation {
    condition     = can(cidrhost(var.cidr, 0))
    error_message = "cidr must be a valid IPv4 CIDR block."
  }
}

variable "azs" {
  description = "Availability zones to spread subnets across."
  type        = list(string)

  validation {
    condition     = length(var.azs) >= 2
    error_message = "At least two AZs are required for a resilient network layout."
  }
}

variable "private_subnets" {
  description = "Private subnet CIDRs, one per AZ (in order)."
  type        = list(string)
}

variable "public_subnets" {
  description = "Public subnet CIDRs, one per AZ (in order)."
  type        = list(string)
}

variable "single_nat_gateway" {
  description = "true = one shared NAT Gateway for all private subnets (cheaper, single point of failure -- fine for dev). false + one_nat_gateway_per_az = true = one NAT per AZ (resilient, ~3x the cost -- use for prod)."
  type        = bool
  default     = true
}

variable "one_nat_gateway_per_az" {
  type    = bool
  default = false
}

variable "flow_logs_retention_days" {
  description = "CloudWatch Logs retention for VPC Flow Logs. Set to 0 to disable flow logs entirely."
  type        = number
  default     = 90
}

variable "tags" {
  type    = map(string)
  default = {}
}
