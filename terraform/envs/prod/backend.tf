terraform {
  backend "s3" {
    bucket         = "wasta-terraform-state"
    key            = "prod/terraform.tfstate"
    region         = "eu-west-1"
    dynamodb_table = "wasta-terraform-locks"
    encrypt        = true
  }
}
