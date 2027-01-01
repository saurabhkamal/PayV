# The private network on AWS where everything will live
# Creates: a VPC, two public subnets, an internet gateway and a route table
# security.tf, compute.tf and alb.tf will place their resources inside it

# ask AWS which zones (separate data centers) this region has
data "aws_availability_zones" "available" { # "data" only reads from AWS, it creates nothing
  state = "available"                       # only zones that are working right now
}

# the network itself
resource "aws_vpc" "main" {            # "resource" creates something; "main" is our name for it in the code
  cidr_block           = "10.0.0.0/16" # its private addresses: 10.0.0.0 to 10.0.255.255
  enable_dns_support   = true          # servers can look up names such as github.com
  enable_dns_hostnames = true          # servers with a public IP also get a DNS name

  tags = { Name = "payv-vpc" } # the name shown in the AWS console
}

# two smaller parts of the network, each in a different zone (the load balancer needs two)
resource "aws_subnet" "public" {
  count                   = 2                                                        # make two copies, numbered 0 and 1
  vpc_id                  = aws_vpc.main.id                                          # put them inside our VPC
  cidr_block              = "10.0.${count.index + 1}.0/24"                           # 10.0.1.0/24 and 10.0.2.0/24
  availability_zone       = data.aws_availability_zones.available.names[count.index] # copy 0 in the first zone, copy 1 in the second
  map_public_ip_on_launch = true                                                     # servers get a public IP, so they can download Docker and the code

  tags = { Name = "payv-public-${count.index + 1}" } # payv-public-1 and payv-public-2
}

# the door between the network and the internet
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id # attach the door to our VPC

  tags = { Name = "payv-igw" } # igw = internet gateway
}

# the directions: send internet traffic through that door
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id # these directions belong to our VPC

  route {                                     # one direction: "to go there, use this"
    cidr_block = "0.0.0.0/0"                  # any address outside the VPC
    gateway_id = aws_internet_gateway.main.id # go out through the internet gateway
  }

  tags = { Name = "payv-public-rt" } # rt = route table
}

# give both subnets those directions
resource "aws_route_table_association" "public" {
  count          = 2                                 # one link for each subnet
  subnet_id      = aws_subnet.public[count.index].id # which subnet: 0, then 1
  route_table_id = aws_route_table.public.id         # which directions it should follow
}