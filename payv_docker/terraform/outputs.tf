# What Terraform prints at the end
# Prints useful results after apply

output "container_id" { # printed after apply
  description = "ID of the running container"
  value       = docker_container.app.id # the ID Docker gave the container (same as in docker ps)
}

output "api_url" {
  description = "Base URL of the API"
  value       = local.application_url # http://localhost:8080
}

output "swagger_url" {
  description = "Interactive API docs"
  value       = "${local.application_url}/docs" # http://localhost:8080/docs (Swagger page)
}

output "health_url" {
  description = "Health check endpoint"
  value       = "${local.application_url}/health" # http://localhost:8080/health
}