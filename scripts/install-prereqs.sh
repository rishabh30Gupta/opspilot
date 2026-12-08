#!/usr/bin/env bash
# Installs the OpsPilot toolchain on Debian/Ubuntu-based Linux.
# Safe to re-run: anything already installed is skipped.
set -euo pipefail

ARCH="$(dpkg --print-architecture)"          # amd64 or arm64
OS_CODENAME="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")"

have() { command -v "$1" >/dev/null 2>&1; }
step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

if ! have apt-get; then
  echo "This script supports Debian/Ubuntu (apt). Install the tools listed in 'make check' manually." >&2
  exit 1
fi

step "Base packages"
sudo apt-get update -y
sudo apt-get install -y curl wget gnupg ca-certificates lsb-release unzip jq git make python3 python3-venv pipx

step "Docker"
if have docker; then
  echo "docker already installed"
else
  sudo apt-get install -y docker.io
  sudo usermod -aG docker "$USER"
  echo "Log out and back in (or run 'newgrp docker') so docker works without sudo."
fi

step "kubectl"
if have kubectl; then
  echo "kubectl already installed"
else
  KVER="$(curl -fsSL https://dl.k8s.io/release/stable.txt)"
  curl -fsSLo /tmp/kubectl "https://dl.k8s.io/release/${KVER}/bin/linux/${ARCH}/kubectl"
  sudo install -m 0755 /tmp/kubectl /usr/local/bin/kubectl
fi

step "Helm"
if have helm; then
  echo "helm already installed"
else
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

step "k3d (local Kubernetes in Docker)"
if have k3d; then
  echo "k3d already installed"
else
  curl -fsSL https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
fi

step "Terraform"
if have terraform; then
  echo "terraform already installed"
else
  wget -qO- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
  echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com ${OS_CODENAME} main" \
    | sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null
  sudo apt-get update -y && sudo apt-get install -y terraform
fi

step "Trivy"
if have trivy; then
  echo "trivy already installed"
else
  wget -qO- https://aquasecurity.github.io/trivy-repo/deb/public.key | sudo gpg --dearmor -o /usr/share/keyrings/trivy.gpg
  echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" \
    | sudo tee /etc/apt/sources.list.d/trivy.list >/dev/null
  sudo apt-get update -y && sudo apt-get install -y trivy
fi

step "cloudflared (free public links, no account needed)"
if have cloudflared; then
  echo "cloudflared already installed"
else
  curl -fsSLo /tmp/cloudflared.deb \
    "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${ARCH}.deb"
  sudo dpkg -i /tmp/cloudflared.deb
fi

step "OCI CLI (optional — only for the Oracle Cloud option)"
if have oci; then
  echo "oci already installed"
elif [ "${INSTALL_OCI:-0}" = "1" ]; then
  pipx install oci-cli
  pipx ensurepath
else
  echo "skipped (run with INSTALL_OCI=1 to install)"
fi

step "Done"
echo "Open a new terminal, then run: make check"
