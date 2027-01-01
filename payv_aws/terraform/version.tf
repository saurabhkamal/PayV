# Which Terraform and which providers
terraform {
  required_version = ">= 1.5" # needs Terraform 1.5 or newer

  required_providers {
    aws = { # lets Terraform create things on AWS
      source  = "hashicorp/aws"
      version = "~> 6.0" # any 6.x version, never 7.0
    }
    random = { # generates the API key
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

