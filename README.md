# VaultBoard: DevSecOps Automated CI/CD Pipeline

VaultBoard is a three-tier web app (React frontend, Express backend, PostgreSQL) used here to demonstrate a **DevSecOps pipeline**: every change is tested, scanned, built, signed and deployed automatically, and nothing is deployed unless every security gate passes.

The focus of this project is **security in the pipeline**, not the application itself.

## Pipeline overview

Triggered on every pull request and push to `main`. Publishing and deployment run on `main` only.

| Stage | Job | Tool | Blocks the pipeline? |
|---|---|---|---|
| Build & test | Backend tests, frontend build | npm | Yes |
| Secret scanning | Gitleaks | Gitleaks | Yes |
| SCA | Filesystem dependency scan | Trivy | Yes (HIGH/CRITICAL, fixable) |
| SAST | Static analysis | Semgrep | Yes |
| Dockerfile lint | Dockerfile best practices | Hadolint | Yes (errors) |
| Container scan | Frontend and backend images | Trivy | Yes (HIGH/CRITICAL, fixable) |
| Container scan | Database image (`postgres`) | Trivy | No, reported only |
| DAST | Running app scan | OWASP ZAP baseline | Yes |
| Publish (main) | Push images to GHCR | Docker Buildx | Yes |
| Supply chain (main) | SBOM (SPDX) and image signing | Syft, Cosign (keyless) | Yes |
| Deploy (main) | Verify signatures, then deploy to EC2 | Cosign, AWS SSM | Yes |

Trivy image results are uploaded to the GitHub Security tab as SARIF. All third-party actions are pinned to full commit SHAs.

### Deployment flow

1. A pull request triggers every job except publish and deploy (these are skipped).
2. When all checks are green, the PR is merged to `main`.
3. The merge pushes signed images to GHCR, runs the ZAP scan, and then runs the deploy job.
4. The deploy job verifies the Cosign signature of each image by digest and **aborts if verification fails**.
5. It authenticates to AWS with GitHub OIDC (no stored AWS keys) and runs the deploy script on the EC2 instance through SSM.
6. The instance pulls the signed images, starts them with Docker Compose and waits for the health check to pass.

## Architecture

```
GitHub Actions ──(push, SBOM, sign)──> GHCR
      │
      │ OIDC (short-lived credentials, scoped to environment "production")
      ▼
AWS SSM ──> EC2 instance (Docker Compose: frontend, backend, Postgres)
```

Infrastructure is defined in Terraform (`aws-infra/`):

- One EC2 instance (Amazon Linux 2023) with an Elastic IP
- Security group allowing only the app port from a CIDR you choose, and **no SSH**
- IMDSv2 required, encrypted root volume
- Instance role limited to SSM access
- GitHub OIDC provider and a deploy role that can only run commands on this one instance, and only from jobs in the `production` environment of this repo

## Running locally

```bash
cp .env.example .env     # set a strong database password
docker compose up --build
```

The app is available at http://localhost:8080.

## Deploying to AWS

### Prerequisites
- AWS account and CLI configured
- Terraform 1.5 or newer
- Both GHCR packages (`vaultboard-backend`, `vaultboard-frontend`) set to **public**, since the instance has no registry credentials
- A GitHub environment named `production` (Settings → Environments)

### Steps

```bash
cd aws-infra
cp terraform.tfvars.example terraform.tfvars   # set allowed_cidr to your IP, e.g. 203.0.113.7/32
terraform init
terraform apply
```

Then add these **repository variables** (Settings → Secrets and variables → Actions → Variables) from the Terraform outputs:

| Variable | Terraform output |
|---|---|
| `AWS_ROLE_ARN` | `github_deploy_role_arn` |
| `INSTANCE_ID` | `instance_id` |
| `AWS_REGION` | `aws_region` |

Wait a few minutes after `apply` for the instance's first-boot script to finish, then merge to `main`. The app URL is the `app_url` output.

### Rebuilding or tearing down

```bash
terraform destroy
```

After any destroy and apply, the instance ID changes, so update `INSTANCE_ID` in GitHub. The deploy role's ARN also changes unless the role has a fixed name.

### Trust policy note

GitHub's OIDC subject for this repo includes numeric owner and repo IDs, for example:

```
repo:<owner>@<owner-id>/<repo>@<repo-id>:environment:production
```

The role's trust policy in `iam.tf` must match this exactly. If the role cannot be assumed, print the token's `sub` claim in a debug step and compare.

## Security design choices

- **Fail-closed deployment:** images are deployed by digest and only after `cosign verify` succeeds.
- **No long-lived cloud credentials:** GitHub OIDC with a role scoped to one repo, one environment and one instance.
- **No inbound SSH:** access and deploys go through SSM.
- **Least privilege:** workflow permissions default to `contents: read` and are raised per job.
- **Pinned dependencies:** actions are pinned to commit SHAs.
- **SBOMs:** generated per image in SPDX format and stored as workflow artifacts.
- **Secrets:** the database password is generated on the server at first boot and is not stored in git or Terraform state.

## Known limitations

- **Scan and push are separate builds.** Images are built and scanned in the build jobs, then rebuilt for the GHCR push. A base-image change between the two could mean the pushed image differs from the scanned one.
- **DAST tests a source build.** The ZAP job scans an image built from the same commit, not the signed image that is deployed.
- **The database image is not signed or verified.** It uses the upstream `postgres` image, which is scanned but reported only.
- **No HTTPS.** The app is served over HTTP on the instance's public IP. Restrict `allowed_cidr` to your own IP, or add a domain and a reverse proxy for TLS.
- **Single instance.** No high availability. Database data lives on the instance's EBS volume, and `terraform destroy` deletes it.
- **Local Terraform state.** State is stored on the machine that ran `apply`. Do not commit it.

## Cost

One small EC2 instance plus a public IPv4 address. Cost depends on region and instance type, so check current AWS pricing. Run `terraform destroy` when you are not demonstrating the project.

## Repository layout

```
.github/workflows/DevSecOps.yml   CI/CD pipeline
.zap/                             ZAP scan rules
backend/                          Express API
frontend/                         React app
aws-infra/                        Terraform for EC2, IAM and OIDC
docker-compose.yml                Local and deployment stack
.env.example                      Environment template
```

