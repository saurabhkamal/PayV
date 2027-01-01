# How to reach AWS
# AWS location to use
provider "aws" {
  region = var.aws_region # which AWS region to build in

  # these labels go on everything we create, so it's easy to find and check later
  default_tags {
    tags = {
      Project   = "payv"
      ManagedBy = "terraform" # Terraform created it
    }
  }
}