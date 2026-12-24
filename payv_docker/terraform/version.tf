# Which Terraform and which provider

terraform {                   # settings for Terraform itself
  required_version = ">= 1.5" # needs Terraform 1.5 or newer

  required_providers {               # plugins this project needs
    docker = {                       # the plugin that lets Terraform control Docker
      source  = "kreuzwerker/docker" # who publishes it and where to download it
      version = "~> 3.0"             # use any 3.x version, but never 4.0 (it could break the code)           
    }
  }
}