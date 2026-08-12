output "organization_id" {
  value = aws_organizations_organization.this.id
}

output "organization_arn" {
  value = aws_organizations_organization.this.arn
}

output "root_id" {
  value = aws_organizations_organization.this.roots[0].id
}

output "organizational_unit_ids" {
  description = "Map of OU name to OU ID, for member-account placement elsewhere."
  value       = { for name, ou in aws_organizations_organizational_unit.this : name => ou.id }
}
