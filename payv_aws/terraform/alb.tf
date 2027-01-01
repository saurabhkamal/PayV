# The load balancer: the public front door of our API
# Creates: a load balancer, a target group (the list of servers), a link to each server and a listener
# uses the subnets from vpc.tf, the firewall from security.tf, and the servers from compute.tf

# We need one public address for the API, so users never call a server directly
resource "aws_lb" "main" {
  # the name shown in the console, and the start of the public URL
  name = "payv-alb"
  # "application" is the type that understands web (HTTP) requests
  load_balancer_type = "application"
  # false = open to the internet; true would make it private
  internal = false
  # attach the firewall that allows port 80 from the internet
  security_groups = [aws_security_group.alb.id]
  # both subnets, because it must be in two zones; [*] means "all of them"
  subnets = aws_subnet.public[*].id
}

# We need a list of servers, so the load balancer knows where it can send requests
resource "aws_lb_target_group" "app" {
  # the name shown in the console
  name = "payv-tg"
  # the port our servers listen on
  port     = 80
  protocol = "HTTP"
  # the network the servers are in
  vpc_id = aws_vpc.main.id

  # We need this so requests go only to servers that are working
  health_check {
    # the page to call; it needs no API key, so the check can get a 200
    path = "/health"
    # the answer that means "I'm working"
    matcher = "200"
    # check every 15 seconds
    interval = 15
    # no answer within 5 seconds counts as a failure
    timeout = 5
    # 2 good answers in a row: start sending requests to it
    healthy_threshold = 2
    # 3 bad answers in a row: stop sending requests to it
    unhealthy_threshold = 3
  }
}

# We need this link because the list starts empty: it adds our servers to it
resource "aws_lb_target_group_attachment" "app" {
  # one link for each server
  count = var.instance_count
  # the list to add to
  target_group_arn = aws_lb_target_group.app.arn
  # the server to add
  target_id = aws_instance.app[count.index].id
  # the port to call on that server
  port = 80
}

# We need a listener because a load balancer ignores all requests until we tell it what to do
resource "aws_lb_listener" "http" {
  # which load balancer this rule is for
  load_balancer_arn = aws_lb.main.arn
  # wait for requests on port 80, the normal port for http://
  port     = 80
  protocol = "HTTP"

  # what to do with each request: pass it to a server in our list
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}