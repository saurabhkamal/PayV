# PayV transaction-risk API on AWS with Terraform

The risk API from [payv_docker](../payv_docker/README.md), moved from a laptop to AWS. Terraform creates
everything: the network, the firewall rules, the server and the load balancer. Callers must send an
**API key** to get a score.

- `GET /health` is open, because the load balancer uses it to check the server.
- `POST /score` returns **401** unless the request has the right `X-API-Key` header.

---

## Architecture

```mermaid
flowchart TD
    user["User (curl)"]
    github["GitHub repo<br/>branch terraform-aws"]

    subgraph vpc["VPC 10.0.0.0/16, us-east-1"]
        alb["Application Load Balancer<br/>across two public subnets<br/>open on port 80"]
        ec2["EC2 server, t3.micro<br/>Docker container with the FastAPI app<br/>port 80 to container port 8000"]
    end

    user -->|"HTTP, port 80"| alb
    alb -->|"port 80, only if /health returns 200"| ec2
    user -.-x|"direct call: blocked by the security group"| ec2
    github -->|"git clone at first boot"| ec2
```

What happens to one request:

1. The user calls the load balancer's public URL.
2. The load balancer's **listener** accepts it on port 80 and forwards it to a healthy server in the
   **target group**.
3. On the server, port 80 leads to port 8000 in the container, where FastAPI checks the key and returns the
   score.

The load balancer requires subnets in two availability zones, so there are two (`us-east-1a` and
`us-east-1b`), even though one server is enough for this task.

---

## The API key

Terraform generates the key with the `random` provider (32 letters and digits). It is never written in the
code:

```
random_password ──► user data ──► docker run -e API_KEY=... ──► os.environ["API_KEY"] in main.py
       └──► output "api_key" (sensitive)
```

In [app/main.py](app/main.py), a dependency runs before `/score`:

```python
def require_api_key(x_api_key: str | None = Header(default=None)):
    if x_api_key is None or not secrets.compare_digest(x_api_key.encode(), API_KEY.encode()):
        raise HTTPException(status_code=401, detail="Missing or invalid API key")
```

- A missing key and a wrong key get the same 401.
- `secrets.compare_digest` compares in constant time, so response times don't reveal how much of a guess was
  right.
- The app doesn't start if `API_KEY` isn't set, so it can't run unprotected by accident.

The inputs, rules and risk levels are the same as in task 1. They are described in the
[task 1 README](../payv_docker/README.md#what-the-api-does).

---

## Folder layout

```
payv_aws/
├── app/
│   ├── main.py            FastAPI app: /health (open) and /score (needs the key)
│   └── requirements.txt
├── Dockerfile             how to build the image (same as task 1)
├── .dockerignore
├── screenshots/           the AWS console during the run
└── terraform/
    ├── version.tf         which Terraform and which providers
    ├── provider.tf        AWS region and default tags
    ├── variable.tf        settings that can be changed
    ├── vpc.tf             the network
    ├── security.tf        the firewall rules
    ├── compute.tf         the API key and the server
    ├── alb.tf             the load balancer
    └── outputs.tf         api_url and api_key
```

### What each Terraform file creates

| File | Creates | Resources |
|---|---|---|
| `vpc.tf` | VPC, two public subnets, internet gateway, route table and its two subnet associations | 7 |
| `security.tf` | One security group for the load balancer, one for the server | 2 |
| `compute.tf` | The random API key and the EC2 server | 2 |
| `alb.tf` | Load balancer, target group, target group attachment, listener | 4 |
| | **Total** | **15** |

`version.tf`, `provider.tf`, `variable.tf` and `outputs.tf` create nothing themselves.

### Variables

| Variable | Default | Meaning |
|---|---|---|
| `aws_region` | `us-east-1` | Region to build in |
| `instance_type` | `t3.micro` | Size of each server |
| `instance_count` | `1` | Number of servers, spread across the two subnets |
| `allowed_cidr_blocks` | `["0.0.0.0/0"]` | Who can reach the load balancer |
| `git_branch` | `terraform-aws` | Branch the server clones. Change it if that branch is merged and deleted |

### Who can talk to whom

| Security group | Lets in | From |
|---|---|---|
| `payv-alb-sg` | Port 80 | `allowed_cidr_blocks` |
| `payv-instance-sg` | Port 80 | **Only** the load balancer's security group |

The server has a public IP so it can download packages and the code, but nobody can call it directly. SSH
(port 22) isn't open.

### How the code reaches the server

A new EC2 server is empty. Its **user data** script runs once, at first boot, and:

1. installs Docker and git,
2. clones this repository (`git_branch`),
3. builds the image from `payv_aws/`,
4. starts the container with the generated key.

The code must therefore be **pushed to GitHub before `terraform apply`**.

The `.tf` files were written on Windows, where lines end in CRLF. Linux can't run a script with those line
endings, so `compute.tf` removes them with `replace(..., "\r", "")`.

---

## How to run

### Prerequisites

- An AWS account, and an IAM user for Terraform (not root) with the `AmazonEC2FullAccess` policy. It covers
  EC2, the VPC, security groups and load balancers.
- AWS CLI, with that user's access key saved in a profile named `payv`:

  ```bash
  aws configure --profile payv     # region: us-east-1
  aws sts get-caller-identity --profile payv
  ```

  The key stays in `~/.aws/` on your machine. Never put it in the repository.
- Docker Desktop, running
- Git Bash

### The `tfaws` shortcut

On the Windows machine used here, Smart App Control blocks Terraform's provider plugins, so Terraform runs in
its official container (as in [task 1](../payv_docker/README.md#why-terraform-runs-in-a-container)). Add this to
`~/.bashrc`, then run `source ~/.bashrc`:

```bash
# Terraform in a container, plus the AWS login (read-only)
tfaws() {
  MSYS_NO_PATHCONV=1 docker run --rm -it -v "$(pwd -W)":/workspace -w /workspace -v "$(cygpath -m "$HOME")/.aws":/root/.aws:ro -e AWS_PROFILE=payv hashicorp/terraform:latest "$@"
}
```

Run it from `payv_aws/terraform/`, because it only shares the current folder. If Terraform works normally on
your machine, run `export AWS_PROFILE=payv` and use `terraform` instead of `tfaws`.

### Deploy

```bash
cd payv_aws/terraform
tfaws init
tfaws validate
tfaws plan -out tfplan
tfaws apply tfplan
```

Applying a saved plan doesn't ask for confirmation: it builds exactly what was planned. **AWS charges start
here** (see [Cost](#cost)).

`apply` finishes before the app is ready, because the server still has to install Docker and build the image.
Until then, the URL can return 502, 503 or 504. Wait a few minutes and try `/health` again.

---

## Results

Terminal output from the run on 1 January 2027.

### 1. Plan and apply: 15 resources

```
Plan: 15 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + api_key = (sensitive value)
  + api_url = (known after apply)
```

```
Apply complete! Resources: 15 added, 0 changed, 0 destroyed.

Outputs:

api_key = <sensitive>
api_url = "http://payv-alb-1146638878.us-east-1.elb.amazonaws.com"
```

<details>
<summary>The 15 resources (<code>tfaws state list</code>, without the two data sources)</summary>

```
aws_instance.app[0]
aws_internet_gateway.main
aws_lb.main
aws_lb_listener.http
aws_lb_target_group.app
aws_lb_target_group_attachment.app[0]
aws_route_table.public
aws_route_table_association.public[0]
aws_route_table_association.public[1]
aws_security_group.alb
aws_security_group.instance
aws_subnet.public[0]
aws_subnet.public[1]
aws_vpc.main
random_password.api_key
```

</details>

### 2. Health check: 200, no key needed

```bash
URL=$(tfaws output -raw api_url)
curl -i "$URL/health"
```

```
HTTP/1.1 200 OK
Date: Fri, 01 Jan 2027 08:11:05 GMT
Content-Type: application/json
Content-Length: 33
Connection: keep-alive
server: uvicorn

{"status":"ok","version":"2.0.0"}
```

### 3. Test data

The key goes straight into a variable, so it never appears on the screen. The transaction is a new device, at
3 am, paying 8 times the customer's usual amount.

```bash
KEY=$(tfaws output -raw api_key)
BODY='{"amount":8000,"avg_amount_90d":1000,"is_new_device":true,"distance_km":5,"hour_of_day":3,"failed_attempts":0}'
```

### 4. `/score` without the key: 401

```bash
curl -i -X POST "$URL/score" -H "Content-Type: application/json" -d "$BODY"
```

```
HTTP/1.1 401 Unauthorized
Date: Fri, 01 Jan 2027 08:14:58 GMT
Content-Type: application/json
Content-Length: 39
Connection: keep-alive
server: uvicorn

{"detail":"Missing or invalid API key"}
```

### 5. `/score` with the key: 200 and a real result

```bash
curl -i -X POST "$URL/score" -H "Content-Type: application/json" -H "X-API-Key: $KEY" -d "$BODY"
```

```
HTTP/1.1 200 OK
Date: Fri, 01 Jan 2027 08:21:19 GMT
Content-Type: application/json
Content-Length: 109
Connection: keep-alive
server: uvicorn

{"risk_score":0.65,"risk_level":"review","reason_codes":["R01_NEW_DEVICE","R03_ODD_HOUR","R05_AMOUNT_SPIKE"]}
```

The score is 0.25 (new device) + 0.10 (odd hour) + 0.30 (amount spike) = **0.65**, which is `review`.

### 6. Invalid input: 422

With the right key but a misspelled field (`failed_attempt` instead of `failed_attempts`), the API says which
field is missing:

```
HTTP/1.1 422 Unprocessable Entity

{"detail":[{"type":"missing","loc":["body","failed_attempts"],"msg":"Field required","input":{"amount":8000,"avg_amount_90d":1000,"is_new_device":true,"distance_km":5,"hour_of_day":3,"failed_attempt":0}}]}
```

### 7. Calling the server directly: blocked

```bash
IP=$(aws ec2 describe-instances --profile payv --filters "Name=tag:Project,Values=payv" "Name=instance-state-name,Values=running" --query "Reservations[0].Instances[0].PublicIpAddress" --output text)
curl -m 10 "http://$IP/health"
```

```
curl: (28) Connection timed out after 10010 milliseconds
```

The same `/health` page works through the load balancer, so the timeout comes from the security group, which
lets in only the load balancer.

### 8. In the AWS console

**The server.** `payv-api-1` is running, with all status checks passed.

![EC2 instance](screenshots/AWS_EC2_instance.png)

**The load balancer.** `payv-alb` is active and internet-facing.

![Load balancer](screenshots/load_balancer.png)

**The target group.** The server passes the `/health` check on port 80, so it receives requests.

![Target group](screenshots/target_groups.png)

**The network.** `payv-vpc` is available.

![VPC](screenshots/vpc.png)

---

## Clean up

```bash
tfaws destroy        # type yes
rm tfplan            # the old plan can't be used again
```

Then check that nothing is left. Each command should print nothing, except that a destroyed server can show
as `terminated` for about an hour (this isn't charged):

```bash
tfaws state list
aws ec2 describe-instances --profile payv --filters "Name=tag:Project,Values=payv" --query "Reservations[].Instances[].[InstanceId,State.Name]" --output text
aws elbv2 describe-load-balancers --profile payv --query "LoadBalancers[].LoadBalancerName" --output text
aws ec2 describe-vpcs --profile payv --filters "Name=tag:Project,Values=payv" --query "Vpcs[].VpcId" --output text
```

Every resource that supports tags has `Project = payv`, so leftovers are easy to find in the AWS console too.

### Result: nothing left

Terraform planned to delete exactly the 15 resources it had created, and deleted all of them:

```
Plan: 0 to add, 0 to change, 15 to destroy.

Destroy complete! Resources: 15 destroyed.
```

What AWS reported afterwards, in `us-east-1`:

| Checked | Left |
|---|---|
| Resources in the Terraform state | 0 |
| EC2 servers | none running; `payv-api-1` shows as `terminated` |
| Disks (EBS volumes) | none |
| Load balancers and target groups | none |
| Elastic IP addresses | none |
| PayV VPC, subnets, internet gateway and security groups | none |

Two things to remember for next time:

- `destroy` needs `terraform.tfstate`, Terraform's record of what it built. If that file is deleted first,
  Terraform no longer knows what to remove, and everything must be deleted by hand.
- To bring the API back, follow [Run it again](#run-it-again). It gets a **new URL and a new API key**.

---

## Run it again

For another run on the same machine. The IAM user, the `payv` profile and the `tfaws` shortcut are already set
up, so they don't need repeating.

**1. Start Docker Desktop**, then go to the Terraform folder:

```bash
cd payv_aws/terraform
```

**2. Build everything.** Charges start here. Expect `15 added`.

```bash
tfaws plan -out tfplan       # always make a new plan, an old one is rejected
tfaws apply tfplan
```

Or in one command, which shows the plan and asks for `yes`: `tfaws apply`

**3. Wait 3 to 5 minutes** while the server installs Docker and builds the image.

**4. Get the new URL and key.** Both change on every run.

```bash
URL=$(tfaws output -raw api_url)
KEY=$(tfaws output -raw api_key)
BODY='{"amount":8000,"avg_amount_90d":1000,"is_new_device":true,"distance_km":5,"hour_of_day":3,"failed_attempts":0}'
```

**5. Test.** Expect 200, 401 and 200.

```bash
curl -i "$URL/health"
curl -i -X POST "$URL/score" -H "Content-Type: application/json" -d "$BODY"
curl -i -X POST "$URL/score" -H "Content-Type: application/json" -H "X-API-Key: $KEY" -d "$BODY"
```

**6. Destroy it the same day.** Expect `15 destroyed`, then run the checks in [Clean up](#clean-up).

```bash
tfaws destroy                # type yes
rm -f tfplan
```

### Before you start, check whether

| If | Then |
|---|---|
| `main.py` or the Dockerfile changed | Push to GitHub first, because the server downloads the code from there |
| The `terraform-aws` branch was merged and deleted | Set `git_branch` to `main` in `variable.tf` |
| `.terraform/` was deleted, a provider version changed, or this is a new machine | Run `tfaws init` first |

---

## Cost

Roughly **$0.05 per hour** with one server, before any free tier or credits: about $0.023 for the load
balancer, $0.015 for three public IP addresses and $0.011 for the server and its disk. That is about $1.20 a
day, or $35 a month if it is forgotten, so destroy it the same day.

---

## Security notes

- **No secrets in the repository.** AWS keys stay in `~/.aws/`. `.gitignore` excludes `*.tfstate`, `tfplan`
  and `.terraform/`.
- **The state file contains the API key in plain text.** `sensitive = true` only hides it on the screen, so
  `terraform.tfstate` must never be shared. A `tfplan` made while the API is running contains it too.
- **Traffic uses HTTP, not HTTPS**, so the key isn't encrypted on its way to the load balancer. That is
  acceptable for a short test. Real use needs a domain, a certificate and an HTTPS listener.
- **The key is also in the server's user data**, so anyone who can read that setting in the AWS account can see
  it. A production setup would keep it in AWS Secrets Manager.
