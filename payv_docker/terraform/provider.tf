# how to reach docker
# Without it, Terraform has no connection to Docker, so it can't build or run anything.
provider "docker" {                    # setup the docker plugin from version.tf
  host = "unix:///var/run/docker.sock" # how to reach Docker Desktop; Docker's connection inside a Linux container
}

# Terraform runs inside a Linux container (Smart App Control blocks the provider on Windows),
# so it uses Docker's Unix socket. With a local Terraform on Windows, use npipe:////./pipe/docker_engine instead
# (npipe = "named pipe", how Windows programs talk to each other).
