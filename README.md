# OpsPilot

A production-style platform on Kubernetes that **provisions itself, deploys itself, watches itself, and explains its own incidents**.

It runs entirely on your own machine at ₹0: a k3d (k3s-in-Docker) cluster, managed with Terraform and ArgoCD, with a free Cloudflare link when you want to show it to someone. The same code also targets Oracle Cloud's Always Free tier (`infra/terraform/oci`).

| Layer | Tooling | Status |
|---|---|---|
| Workload | `uptime-checker`: FastAPI service that probes URLs and exposes Prometheus metrics | ✅ Phase 1 |
| Packaging | Helm chart: probes, resource limits, non-root, read-only FS, ServiceMonitor, Ingress, PDB | ✅ Phase 1 |
| CI | GitHub Actions: tests, lint, multi-arch build, Trivy scan, Helm lint, Terraform validate | ✅ Phase 1 |
| Platform as code | Terraform (helm + kubernetes providers): namespaces, ArgoCD, kube-prometheus-stack | ✅ Phase 2 |
| GitOps | ArgoCD app-of-apps; CI commits the new image tag, ArgoCD deploys it | ✅ Phase 2 |
| Observability | Prometheus + Grafana dashboards, alert rules, alert + recovery notifications | Phase 3 |
| Safe releases | Argo Rollouts canary with automatic rollback on error rate | Phase 4 |
| Runtime security | Falco | Phase 4 |
| AI incident summarizer | Alertmanager webhook → events, logs, recent deploys → LLM → Telegram | Phase 5 |
| Cloud option | Terraform for an OCI Always Free ARM VM running k3s | ✅ ready, unused |

See **[docs/PLAN.md](docs/PLAN.md)** for the checklist and **[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)** for the design.

## Quick start

```bash
./scripts/install-prereqs.sh   # one time: docker, kubectl, helm, k3d, terraform, trivy, cloudflared
make check                     # confirm the tools
make test                      # unit tests
make up                        # k3d cluster + ArgoCD + Prometheus/Grafana + GitOps root app (≈5 min)
make passwords                 # Grafana and ArgoCD admin passwords
```

Then open:

| What | URL |
|---|---|
| ArgoCD | http://argocd.localhost:8081 |
| Grafana | http://grafana.localhost:8081 |
| uptime-checker | http://uptime.localhost:8081/status |

Share it publicly (free, no account): `make tunnel-app` or `make tunnel-grafana` prints an `https://….trycloudflare.com` link.

Tear down: `make down`.

## Repo layout

```
app/uptime-checker/       FastAPI service, tests, Dockerfile
charts/uptime-checker/    Helm chart
gitops/                   What ArgoCD deploys (apps + per-env values)
infra/terraform/local/    Platform on the local cluster (ArgoCD, monitoring)
infra/terraform/oci/      Optional: Oracle Cloud Always Free VM + k3s
local/                    k3d cluster config
scripts/                  prerequisite install/check scripts
.github/workflows/        CI
docs/                     plan and architecture
```
