# The results Terraform shows after it finishes creating the infrastructure
# Creates nothing on AWS; it only shows values from the other files
# api_url comes from alb.tf, api_key comes from compute.tf

# We need the address to call our API, and AWS only decides it when the load balancer is created
output "api_url" {
  description = "Public URL of the API"
  value       = "http://${aws_lb.main.dns_name}"
}

# We need the key to call /score, because Terraform made it.
output "api_key" {
  description = "Key to send in the X-API-Key header"
  value       = random_password.api_key.result
  # hides the key on the screen, so it isn't shown by accident
  sensitive = true
}