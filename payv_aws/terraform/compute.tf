# The API key and the server that runs our API
# Creates: a random API key and the EC2 server(s)
# Uses the subnets from vpc.tf and the firewall from security.tf; alb.tf will send requests here

# We need a secret key that nobody can guess, so Terraform makes a random one
resource "random_password" "api_key" {
  # long enough that it can't be guessed
  length = 32
  # letters and numbers only, so symbols can't break the startup script or curl
  special = false
}

# We need an operating system for the server, so we ask AWS for the latest Amazon Linux 2023
data "aws_ami" "amazon_linux" {
  # if several match, take the newest
  most_recent = true
  # only images published by Amazon itself, so we don't use a stranger's image
  owners = ["amazon"]

  filter {
    # search by the image name; * means "any version"
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# We need a server to run our container
resource "aws_instance" "app" {
  # how many servers to make (1, from variable.tf)
  count = var.instance_count
  # which operating system to install: the one found above
  ami = data.aws_ami.amazon_linux.id
  # how big the server is (t3.micro, from variable.tf)
  instance_type = var.instance_type
  # which subnet to put it in; % 2 takes turns between our two subnets
  subnet_id = aws_subnet.public[count.index % 2].id
  # attach the firewall that lets in only the load balancer
  vpc_security_group_ids = [aws_security_group.instance.id]

  # a new server is empty, so this script sets it up; it runs once, at first boot
  # replace() removes Windows line endings, because Linux can't run a script that has them
  user_data = replace(<<-EOF
    #!/bin/bash
    # stop if any step fails
    set -e
    # install Docker (to run the app) and git (to download the code)
    dnf install -y docker git
    # start Docker now, and again after every reboot
    systemctl enable --now docker
    # download our code from GitHub
    git clone -b ${var.git_branch} --depth 1 https://github.com/saurabhkamal/PayV.git /opt/payv
    # build the image from the task 2 folder
    docker build -t payv-api /opt/payv/payv_aws
    # start the app: port 80 on the server leads to port 8000 in the container
    docker run -d --name payv-api --restart unless-stopped -p 80:8000 -e API_KEY=${random_password.api_key.result} payv-api
  EOF
  , "\r", "")

  # the script only runs at first boot, so if it changes we need a new server
  user_data_replace_on_change = true

  # wait for the internet route, otherwise the script can't download anything
  depends_on = [aws_route_table_association.public]

  # so we can recognise it in the console
  tags = { Name = "payv-api-${count.index + 1}" }
}