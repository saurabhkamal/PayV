# Declares the inputs (names, ports) and their rules. 
# You can reuse the same code with different settings.

variable "project_name" { # input: name of the project
  description = "Name used for the image and container"
  type        = string
} # no default, so the value must come from terraform.tfvars 


variable "environment" { # input: which environment this is
  description = "Deployment environment"
  type        = string
  default     = "dev" # used when terraform.tfvars doesn't set it  
}

variable "internal_port" { # input: port inside the container
  description = "Port the app listens on inside the container"
  type        = number # must be a number 
}                      # must match the port in the Dockerfile (8000)

variable "external_port" { # input: port on your machine
  description = "Port on your machine that maps to the container"
  type        = number

  validation {                                                              # a rule the value must pass
    condition     = var.external_port >= 1024 && var.external_port <= 65535 # allowed range: 1024 to 65535
    error_message = "external port must be between 1024 and 65535"          # shown if the rule fails 
  }
}

