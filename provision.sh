#!/usr/bin/env bash
# One-time setup for a fresh Ubuntu 24.04 VPS. Run as root:
#   bash provision.sh https://<github-pat>@github.com/<you>/<this-repo>.git
set -euo pipefail
REPO_URL="${1:?usage: bash provision.sh <repo-clone-url-with-PAT>}"

apt-get update
apt-get install -y git tmux curl jq ripgrep ca-certificates

curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
apt-get install -y nodejs
npm install -g @anthropic-ai/claude-code

id -u agent &>/dev/null || useradd -m -s /bin/bash agent

sudo -u agent bash -c "
  set -e
  cd ~
  [ -d business ] || git clone '$REPO_URL' business
  cd business
  chmod +x supervisor.sh scripts/*.sh
  git config user.name 'business-agent'
  git config user.email 'agent@localhost'
"

# Headless Chromium for Playwright (browser as agent, system deps as root)
npx -y playwright install-deps chromium
sudo -u agent bash -c "cd ~/business && npx -y playwright install chromium"

cp /home/agent/business/agent.service /etc/systemd/system/agent.service
systemctl daemon-reload
systemctl enable agent

cat <<'EOF'

Provisioned. Remaining steps:
  1. cp /home/agent/business/.env.example /home/agent/business/.env  (then fill it in)
  2. chown agent:agent /home/agent/business/.env && chmod 600 /home/agent/business/.env
  3. systemctl start agent
  4. journalctl -u agent -f        # watch it think
EOF
