# Settings for the project, all in one place
# Creates nothing on AWS, gives each setting a name, a type, and a default value
# other files read these values with var.<name>
# related to other files
variable "aws_region" {
  description = "AWS region to build in"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "Size of each EC2 server"
  type        = string
  default     = "t3.micro"
}

variable "instance_count" {
  description = "How many EC2 servers to run"
  type        = number
  default     = 1 # one is enough for testing
}

variable "allowed_cidr_blocks" {
  description = "IP ranges allowed to call the load balancer"
  type        = list(string)
  default     = ["0.0.0.0/0"] # everyone; the API protects /score
}

variable "git_branch" {
  description = "GitHub branch the server clones"
  type        = string
  default     = "terraform-aws"
}