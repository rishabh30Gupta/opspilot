# Architecture

```mermaid
flowchart LR
  dev[git push] --> gha[GitHub Actions<br/>test · Trivy · build]
  gha --> ghcr[(GHCR image)]
  gha -->|commit new tag| repo[(GitHub repo<br/>gitops/)]

  subgraph laptop["Your machine · k3d cluster (k3s in Docker)"]
    tf[Terraform<br/>infra/terraform/local] -.installs.-> argo
    tf -.installs.-> prom
    argo[ArgoCD] -->|syncs| app[uptime-checker]
    app --> prom[Prometheus]
    prom --> graf[Grafana]
    prom --> am[Alertmanager]
    am --> sum[incident-summarizer<br/>Phase 5]
    traefik[Traefik ingress :8081] --> app
    traefik --> graf
    traefik --> argo
  end

  repo --> argo
  ghcr --> app
  sum --> tg[Telegram]
  am --> tg
  cf[Cloudflare quick tunnel] --> traefik
  viewer[Recruiter's browser] --> cf
```

## Design decisions

| Decision | Why |
|---|---|
| Local k3d cluster | ₹0 and no card. k3s is a CNCF-certified Kubernetes, so manifests, Helm and ArgoCD behave the same as on EKS/GKE. |
| Terraform for the platform, ArgoCD for apps | Terraform owns slow-changing infrastructure (ArgoCD, monitoring). ArgoCD owns fast-changing workloads. That split mirrors how platform teams work. |
| Root app via the `argocd-apps` chart | Avoids `kubernetes_manifest`, which fails on the first plan because ArgoCD's CRDs don't exist yet. |
| Pinned chart versions | Upgrades happen on purpose, in a PR, never by surprise. |
| CI commits the image tag | Git is the single source of truth: the deployed version is always visible in history and can be reverted with `git revert`. |
| Cloudflare quick tunnel | Free public HTTPS link with no account or open ports, for demos. |
| OCI Terraform kept | Same platform moves to a real cloud VM when a card is available, with no rewrite. |
| LLM summarizer is advisory only | It explains; it never acts. Rollback stays with Argo Rollouts. |

## Security baseline
- Containers run as non-root with a read-only root filesystem and all capabilities dropped.
- Trivy fails CI on fixable CRITICAL vulnerabilities; HIGH+ results go to GitHub's Security tab.
- Generated admin passwords (Grafana) live in Terraform state on your machine, never in Git.
- `.gitignore` blocks tfstate, tfvars, kubeconfigs, keys and `.env` files.
