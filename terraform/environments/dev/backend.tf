terraform {
  backend "s3" {
    bucket         = "acme-terraform-state-dev"
    key            = "aws-landing-zone-foundation/dev/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-state-locks"
    encrypt        = true
  }
}
