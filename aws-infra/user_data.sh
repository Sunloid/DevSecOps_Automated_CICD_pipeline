#!/bin/bash
set -euxo pipefail

# ---- Docker + git ----
dnf update -y
dnf install -y docker git
systemctl enable --now docker

# ---- docker compose plugin ----
mkdir -p /usr/local/lib/docker/cli-plugins
curl -fsSL "https://github.com/docker/compose/releases/download/v2.29.7/docker-compose-linux-x86_64" \
  -o /usr/local/lib/docker/cli-plugins/docker-compose
chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

# ---- App files (compose file + .env template come from your public repo) ----
git clone https://github.com/Sunloid/DevSecOps_Automated_CICD_pipeline.git /opt/vaultboard
cd /opt/vaultboard

# Random DB password generated on the server, never stored in git or Terraform state
cp .env.example .env
PW=$(openssl rand -hex 16)
sed -i -E "s|^([A-Za-z_]*PASSWORD)=.*|\1=${PW}|" .env
chmod 600 .env

# ---- Deploy script, called by the pipeline through SSM ----
cat > /usr/local/bin/vaultboard-deploy <<'EOF'
#!/bin/bash
set -euo pipefail
SHA="$1"; BACKEND_REF="$2"; FRONTEND_REF="$3"

cd /opt/vaultboard
git fetch origin main
git checkout --force "$SHA"

cat > docker-compose.deploy.yml <<EOT
services:
  backend:
    image: ${BACKEND_REF}
  frontend:
    image: ${FRONTEND_REF}
EOT

COMPOSE="docker compose -f docker-compose.yml -f docker-compose.deploy.yml"
$COMPOSE pull backend frontend
$COMPOSE up -d --no-build --remove-orphans
docker image prune -f

curl -fsS --retry 30 --retry-delay 2 --retry-connrefused http://localhost:8080/api/health
echo "Deployed $SHA"
EOF
chmod +x /usr/local/bin/vaultboard-deploy