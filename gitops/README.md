# gitops/

Everything ArgoCD deploys lives here. Nothing is applied with `kubectl` by hand.

```
gitops/
  apps/     Argo CD Application manifests. The opspilot-root app (created by Terraform) syncs this folder.
  values/   Per-environment Helm values. CI updates image tags here after each build on main.
  hirescope/  Extra manifests for Hirescope (its SealedSecret).
```

**Flow:** push to `main` → CI tests, scans and pushes `ghcr.io/…/opspilot-uptime-checker:sha-<commit>` → CI commits the new tag into `values/uptime-checker.yaml` → ArgoCD notices within 60 s and rolls it out.

To add a new app, add an `Application` file in `apps/` and its values file in `values/`, then merge.

## Hirescope

Hirescope's chart lives in its own repo (`rishabh30Gupta/hirescope`, `deploy/helm/hirescope`). `apps/hirescope.yaml`
combines that chart with `values/hirescope.yaml` from here, and applies `hirescope/` for its secrets. Hirescope's CI
commits `sha-<commit>` into `values/hirescope.yaml` after each build on its main branch.

First deploy:

1. Merge this; ArgoCD syncs the `sealed-secrets` and `hirescope` apps (hirescope waits for its Secret).
2. `./scripts/seal-hirescope-secrets.sh`, then commit and push `hirescope/sealedsecret.yaml`.
3. Open http://hirescope.localhost:8081. Load jobs now instead of on the hour:
   `kubectl -n hirescope create job --from=cronjob/hirescope-ingest ingest-now`
