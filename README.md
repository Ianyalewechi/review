# wasta-infra

Terraform for the Wasta platform in Ireland (`eu-west-1`). UAT is the live stack. Production is defined and is not applied.

Application images, Compose, and GitHub Actions live in [`wasta-api`](https://github.com/blupqy/wasta-api).

## Layout

```
terraform/
  modules/   # networking, ecr, rds, elasticache, alb, ecs, ssm
  envs/uat/  # applied
  envs/prod/ # defined, not applied
docs/        # deployment / cloud security checklist
```

## Docker Compose vs managed Postgres / Redis

Compose is in **wasta-api**. Use it for local DX; AWS uses RDS and ElastiCache from this repo.

| Mode | Command (from wasta-api) | What runs |
|---|---|---|
| Full local | `docker compose --profile local up --build` | Postgres + Redis + API + worker |
| App only (managed deps) | `docker compose up --build api worker` | API + worker only; `DATABASE_URL` / `REDIS_URL` must point at RDS / ElastiCache |

Impact of switching to managed services:
- Keep Compose for **local developer DX** (`--profile local`).
- In AWS, **do not** run Postgres/Redis as ECS tasks — use **RDS** and **ElastiCache** (provisioned by Terraform below).
- For laptop → cloud DB (rare), set `DATABASE_URL`/`REDIS_URL` in your shell/`.env` and start **only** `api`/`worker` (no `--profile local`). Reach the private database with SSM port-forward.

## Secrets: cost-effective + secure

**Recommended default for this stack**

| Secret type | Store | Why |
|---|---|---|
| App secrets (JWT, Twilio, Sumsub, …) | **SSM Parameter Store `SecureString`** | Standard tier is **free**; KMS-encrypted; IAM + CloudTrail |
| RDS master password / `DATABASE_URL` | SSM SecureString (Terraform writes it) or Secrets Manager if you need **auto-rotation** | Rotation → Secrets Manager (~$0.40/secret/mo) |
| CI → AWS | **GitHub OIDC** + IAM role | No long-lived AWS keys in GitHub |

Avoid: committing `.env`, baking secrets into images, Docker Hub private env files as source of truth, plaintext GitHub Actions variables for production credentials.

Local and laptop runs use a gitignored `.env`. UAT injects the same variable names from SSM into the ECS task. The app does not call SSM itself.

## Terraform (UAT)

One environment, `terraform/envs/uat`, VPC `10.30.0.0/16`, in Ireland. UAT runs one NAT gateway, one API task, one worker, one Redis node, and a single-AZ database. The load balancer still spans two zones, which is an AWS requirement. State key: `uat/terraform.tfstate`.

Bootstrap the state bucket and lock table once, then:

```bash
cd terraform/envs/uat
terraform init
terraform plan
terraform apply
```

Replace every `REPLACE_ME` SSM parameter before the first deploy. Put the `github_deploy_role_arn` output into the GitHub Environment `uat` as secret `AWS_DEPLOY_ROLE_ARN`. Deploys run from `wasta-api` on the `staging` branch.

The bank VPN is defined on the production stack only. UAT has no tunnel to the bank.

## Terraform (production)

`terraform/envs/prod` is a second stack in the same Ireland region and the same state bucket, at key `prod/terraform.tfstate`. It does not share UAT's VPC, database, cache, image repository, or deploy role. The network is `10.40.0.0/16`.

Production sizing:

| Piece | Setting |
|---|---|
| API tasks | 2 |
| Worker tasks | 2 |
| Postgres | Multi-AZ `db.t4g.small`, 7-day backups, deletion protection |
| Redis | Multi-AZ, two nodes, failover on |
| NAT | One, same as UAT |
| Load balancer | Two zones, HTTP only until a hostname and certificate exist |
| Bank VPN | Static tunnels to `37.61.211.237` for `192.168.14.0/24` and `10.119.27.0/24`, attached to this VPC |

The VPN connection is created with the rest of this stack. Both tunnels use one pre-shared key. AWS assigns the two gateway addresses at creation, while the tunnels are still down, and bills the connection hourly from then. After apply:

```bash
terraform output bnmb_vpn_tunnel1_address
terraform output bnmb_vpn_tunnel2_address
terraform output -raw bnmb_vpn_preshared_key
```

Those two addresses go in the bank form as the BluPqy gateway. The key is the shared pre-shared key. Phase 1 lifetime is 28800 seconds and phase 2 is 3600 seconds with Diffie-Hellman group 14. AWS cannot use the bank form's 86400, 43200, and disabled PFS. The private route table sends `192.168.14.0/24` and `10.119.27.0/24` through the virtual private gateway. Tunnel activity is written to the CloudWatch log group `/wasta-prod/bnmb-vpn`.

`NODE_ENV` is `production` in the task definition for both stacks. A `NODE_ENV` line in a secrets file is not injected.

This stack is not applied. Applying it starts a second bill, on the order of the earlier 99.5% estimate, and it does not change UAT. SSM parameters are created under `/wasta-prod/` with placeholders. Terraform ignores later edits to those values, except `DATABASE_URL` and `REDIS_URL`, which it keeps pointed at the production database and cache.

```bash
cd terraform/envs/prod
terraform init
terraform plan
terraform apply
```

After apply, create a GitHub Environment named `production` and store `github_deploy_role_arn` as `AWS_DEPLOY_ROLE_ARN`. A push to `main` runs **Deploy ECS** against production. A push to `staging` runs the same workflow against UAT. Run workflow deploys UAT when the selected branch is `staging`. Replace every `REPLACE_ME` parameter before the first production image roll. Set `HOST_URL` to the public `https://` origin once that hostname exists. Until then the task uses `http://` plus the load balancer name, and the API does not redirect HTTP to localhost.
