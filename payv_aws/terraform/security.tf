# The firewall rules: who is allowed to talk to whom
# Creates: two security groups, one for the load balancer and one for the servers
# alb.tf will use the first one, compute.tf will use the second one

# We need this so people on the internet can reach the load balancer, but only on port 80
resource "aws_security_group" "alb" {
  # the name shown in the AWS console
  name = "payv-alb-sg"
  # tells anyone reading the console what this group is for
  description = "Load balancer: open to the internet on port 80"
  # a security group must belong to a network, so we say which one
  vpc_id = aws_vpc.main.id

  # ingress = traffic coming in; anything not listed here is blocked
  ingress {
    description = "HTTP from allowed addresses"
    # from port 80 to port 80 means only port 80, the normal port for http://
    from_port = 80
    to_port   = 80
    # web traffic uses tcp
    protocol = "tcp"
    # who may come in: the list from variable.tf (everyone, for now)
    cidr_blocks = var.allowed_cidr_blocks
  }

  # egress = traffic going out; needed so the load balancer can pass requests to the servers
  egress {
    description = "Allow all outgoing traffic"
    # 0 to 0 with protocol "-1" means every port and every protocol
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    # to any address
    cidr_blocks = ["0.0.0.0/0"]
  }

  # so we can recognise it in the console
  tags = { Name = "payv-alb-sg" }
}

# We need this so nobody can skip the load balancer and call a server directly
resource "aws_security_group" "instance" {
  # the name shown in the AWS console
  name = "payv-instance-sg"
  # tells anyone reading the console what this group is for
  description = "Servers: reachable only from the load balancer"
  # same network as the load balancer
  vpc_id = aws_vpc.main.id

  ingress {
    description = "HTTP from the load balancer only"
    # port 80 on the server leads to our app in the container
    from_port = 80
    to_port   = 80
    protocol  = "tcp"
    # the key line: we allow the load balancer's group, not any IP address
    security_groups = [aws_security_group.alb.id]
  }

  # needed so the server can download Docker and our code when it starts
  egress {
    description = "Allow all outgoing traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # so we can recognise it in the console
  tags = { Name = "payv-instance-sg" }
}