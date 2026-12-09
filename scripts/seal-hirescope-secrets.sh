#!/usr/bin/env bash
# Generates Hirescope's secrets and writes them, encrypted for this cluster, to gitops/hirescope/sealedsecret.yaml.
# Nothing readable is written to disk or printed. Commit the file; ArgoCD applies it and the controller decrypts it.
#
#   ./scripts/seal-hirescope-secrets.sh
#   ADZUNA_APP_ID=... ADZUNA_APP_KEY=... ./scripts/seal-hirescope-secrets.sh    # with Adzuna keys
#
# Re-running makes NEW secrets: existing logins are signed out, and the application kits stored with the
# old DATA_KEY can no longer be read. Postgres keeps the password it was first created with, so after a
# re-run on an existing cluster also reset it or delete the hirescope-postgres PVC.
set -euo pipefail
cd "$(dirname "$0")/.."

for bin in kubectl kubeseal openssl; do
  command -v "$bin" >/dev/null || { echo "missing: $bin (kubeseal: https://github.com/bitnami-labs/sealed-secrets/releases)"; exit 1; }
done
kubectl -n kube-system rollout status deploy/sealed-secrets-controller --timeout=60s >/dev/null \
  || { echo "sealed-secrets-controller isn't running yet; wait for ArgoCD to sync the sealed-secrets app"; exit 1; }

out=gitops/hirescope/sealedsecret.yaml
if [[ -f $out && ${FORCE:-0} != 1 ]]; then
  echo "$out exists. Re-running rotates every secret (see the top of this script). Set FORCE=1 to do it."
  exit 1
fi

jwt=$(openssl rand -hex 32)
data_key=$(openssl rand 32 | base64 | tr '+/' '-_')     # Fernet key: url-safe base64 of 32 random bytes
pg=$(openssl rand -hex 24)

args=(--from-literal=JWT_SECRET="$jwt" --from-literal=DATA_KEY="$data_key" --from-literal=POSTGRES_PASSWORD="$pg")
[[ -n ${ADZUNA_APP_ID:-} ]] && args+=(--from-literal=ADZUNA_APP_ID="$ADZUNA_APP_ID")
[[ -n ${ADZUNA_APP_KEY:-} ]] && args+=(--from-literal=ADZUNA_APP_KEY="$ADZUNA_APP_KEY")

kubectl create secret generic hirescope-secrets -n hirescope "${args[@]}" --dry-run=client -o yaml \
  | kubeseal --format yaml > "$out"
unset jwt data_key pg
echo "wrote $out (encrypted). Commit and push it; ArgoCD creates the Secret in the hirescope namespace."
