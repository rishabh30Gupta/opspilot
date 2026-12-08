# gitops/

Everything ArgoCD deploys lives here. Nothing is applied with `kubectl` by hand.

```
gitops/
  apps/     Argo CD Application manifests. The opspilot-root app (created by Terraform) syncs this folder.
  values/   Per-environment Helm values. CI updates image tags here after each build on main.
```

**Flow:** push to `main` → CI tests, scans and pushes `ghcr.io/…/opspilot-uptime-checker:sha-<commit>` → CI commits the new tag into `values/uptime-checker.yaml` → ArgoCD notices within 60 s and rolls it out.

To add a new app, add an `Application` file in `apps/` and its values file in `values/`, then merge.
