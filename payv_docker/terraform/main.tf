# the image and the container
# Builds the image from the Dockerfile and runs the container from it, 
# and rebuilds when app/ or the Dockefile changes

resource "docker_image" "app" { # builds a docker image; "app" is Terraform's own name for it
  name = local.image_name       # image name: tag - payv-api:dev

  build {                            # build it from a Dockerfile (like docker build)
    context    = "${path.module}/.." # payv_docker/, where the Dockerfile is                  
    dockerfile = "Dockerfile"        # the file inside that folder
  }

  # Rebuild the image when any app file or the Dockefile changes
  triggers = {                                                             # If any value here changes, Terraform rebuilds the image
    main_hash         = filesha1("${path.module}/../app/main.py")          # fingerprint of the app code
    requirements_hash = filesha1("${path.module}/../app/requirements.txt") # fingerprint of the package list
    dockerfile_hash   = filesha1("${path.module}/../Dockerfile")           # fingerprint of the Dockerfile
  }
}

resource "docker_container" "app" { # run a container; "app" is Terraforms's own name for it
  name  = local.container_name      # container name - payv-dev
  image = docker_image.app.image_id # run the image built above (Terraform builds it first)

  ports {                        # connect a port on your machine to one in the container
    internal = var.internal_port # inside the container: 8000
    external = var.external_port # on your machine: 8080
  }
}
