#!/usr/bin/env bash
# Prints the version of each required tool and fails if any is missing.
set -uo pipefail

missing=0
check() {
  local name="$1"; shift
  if command -v "$name" >/dev/null 2>&1; then
    printf '  \033[32m✔\033[0m %-10s %s\n' "$name" "$("$@" 2>/dev/null | head -1)"
  else
    printf '  \033[31m✘\033[0m %-10s not installed\n' "$name"
    missing=1
  fi
}

echo "OpsPilot prerequisites:"
check docker    docker --version
check kubectl   kubectl version --client
check helm      helm version --short
check k3d       k3d version
check terraform terraform version
check trivy     trivy --version
check cloudflared cloudflared --version
check python3   python3 --version
check git       git --version

if command -v docker >/dev/null 2>&1 && ! docker info >/dev/null 2>&1; then
  echo "  ! docker is installed but the daemon isn't reachable (start it, or add yourself to the docker group)."
  missing=1
fi

if [ "$missing" -ne 0 ]; then
  echo; echo "Missing tools. Run ./scripts/install-prereqs.sh"; exit 1
fi
echo; echo "All good."
