# Security checklist (deployment / cloud)

Use this before promoting to UAT/prod. Tick items in PRs or runbooks.

## Secrets & credentials
- [ ] No secrets in git (`.env`, PEM files, tfstate with plaintext passwords reviewed)
- [ ] Production secrets only in SSM SecureString (or Secrets Manager for rotating DB creds)
- [ ] ECS tasks receive secrets via task definition `secrets:` (not baked into the image)
- [ ] GitHub Actions uses OIDC to assume deploy role (no static `AWS_ACCESS_KEY_ID` in prod)
- [ ] JWT keys are unique per environment; prod keys never reused in CI/local
- [ ] Third-party keys (Twilio, Sumsub, ElasticEmail) scoped to least privilege / test vs live
- [ ] Parameter/`REPLACE_ME` placeholders replaced before first traffic

## Network & exposure
- [ ] RDS and ElastiCache are **private** (no public accessibility)
- [ ] Security groups: ALB → ECS:3001 only; ECS → Postgres:5432 / Redis:6379 only
- [ ] ECS tasks in private subnets; egress via NAT (or VPC endpoints where practical)
- [ ] ALB terminates TLS (ACM) in prod; HTTP→HTTPS redirect enabled
- [ ] Admin/API rate limits enabled; webhook routes verify signatures (Sumsub/Twilio)

## Compute & images
- [ ] Images from **ECR** (not mutable `latest`-only in prod — prefer digest/sha tags)
- [ ] ECR scan-on-push enabled; critical CVEs blocked or ticketed
- [ ] Containers run as non-root (Dockerfile `USER wasta`)
- [ ] API and worker are separate ECS services (`APP_ROLE=api|worker`)
- [ ] Migrations run as one-off task before rolling deploy
- [ ] Deployment circuit breaker + rollback enabled on ECS services

## Identity & access
- [ ] IAM roles for tasks/execution are least-privilege (no `*` on data stores in task role unless required)
- [ ] Human access via SSO/IAM Identity Center; MFA required
- [ ] No SSH to app hosts. Human access uses SSM Session Manager, with no bastion and no open port 22
- [ ] Separate AWS accounts or strong isolation for prod (recommended)

## Data protection
- [ ] RDS storage encryption on; backups retained (prod Multi-AZ + retention ≥ 7 days)
- [ ] Redis at-rest + in-transit encryption on
- [ ] TLS to Postgres (`sslmode=require`) from the app
- [ ] PII minimized in logs; Sentry scrubbing configured if enabled

## Observability & response
- [ ] CloudWatch log groups with retention; no secrets logged
- [ ] Alarms on 5xx, CPU/memory, RDS storage, ECS failed deployments
- [ ] Container Insights enabled on the ECS cluster
- [ ] Incident runbook: rotate SSM params, force new ECS deployment, revoke IAM keys

## Application hardening
- [ ] Helmet and CORS configured appropriately for each environment
- [ ] Health endpoint is non-sensitive (`/api/v1/health`)
- [ ] Error responses use the envelope (no stack traces to clients)
- [ ] Dependency updates / Dependabot or Renovate enabled

## Supply chain & CI
- [ ] `pnpm-lock.yaml` committed; CI uses `--frozen-lockfile`
- [ ] PRs require CI green before merge
- [ ] Deploy workflow gated on GitHub Environment protection (prod reviewers)
- [ ] `.dockerignore` excludes `.env`, tests secrets, and docs noise
