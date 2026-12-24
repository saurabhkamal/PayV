# names built from the variables and reuses them everywhere.
# If the project name changes, every name updates with it.

locals {                                                         # values built once from the variables, reused in other files
  container_name  = "${var.project_name}-${var.environment}"     # container name, payv-dev
  image_name      = "${var.project_name}-api:${var.environment}" # image name:tag, payv-api:dev
  application_url = "http://localhost:${var.external_port}"      # where to open the API, http://localhost:8080
}

