## Backend values are intentionally not interpolated (Terraform disallows
## variables in backend blocks). Override at init time via -backend-config,
## e.g.:
##   terraform init \
##     -backend-config="bucket=acme-terraform-state-mgmt" \
##     -backend-config="key=aws-landing-zone-foundation/management/terraform.tfstate" \
##     -backend-config="region=us-east-1" \
##     -backend-config="dynamodb_table=terraform-state-locks"
terraform {
  backend "s3" {
    bucket         = "acme-terraform-state-mgmt"
    key            = "aws-landing-zone-foundation/management/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-state-locks"
    encrypt        = true
  }
}
