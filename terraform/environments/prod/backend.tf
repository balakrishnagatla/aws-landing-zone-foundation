terraform {
  backend "s3" {
    bucket         = "acme-terraform-state-prod"
    key            = "aws-landing-zone-foundation/prod/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-state-locks"
    encrypt        = true
  }
}
