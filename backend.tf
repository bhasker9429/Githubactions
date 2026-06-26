terraform {
  backend "s3" {
    bucket         = "vijay-terraform-state-bucket-for-all-environments"
    key            = "prod/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
  }
}