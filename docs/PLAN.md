# OpsPilot build plan

Runs fully on your own machine (no cloud, no card). Each phase ends with something that runs and a commit you can demo.

## Phase 0 — Setup
- [x] Repo structure, Makefile, prerequisite scripts
- [x] `make test` passes on your machine
- [ ] `./scripts/install-prereqs.sh` then `make check` shows all ✔
- [ ] Push to GitHub as a **public** repo named `opspilot` (steps below)

## Phase 1 — First workload
- [x] `uptime-checker` service: Prometheus metrics, health probes, error injection, 9 tests
- [x] Multi-stage, non-root Dockerfile
- [x] Helm chart: probes, resources, securityContext, ServiceMonitor, Ingress, PDB
- [x] CI: ruff, pytest, multi-arch image, Trivy, Helm lint, Terraform validate
- [ ] First green CI run on GitHub; make the GHCR package public (steps below)

## Phase 2 — Platform as code + GitOps
- [x] Terraform (`infra/terraform/local`): namespaces, ArgoCD, kube-prometheus-stack, root app
- [x] `gitops/` app-of-apps; CI commits the new image tag after each build
- [ ] `make up` → ArgoCD shows `uptime-checker` **Synced / Healthy**
- [ ] Change a target in `gitops/values/uptime-checker.yaml`, push, and watch ArgoCD roll it out with no `kubectl`

**Done when:** a merge to `main` reaches the cluster with no manual step.

## Phase 3 — Observability
- [ ] Grafana dashboard (JSON in Git, loaded by the sidecar): target uptime, probe latency p95, request rate, error rate
- [ ] PrometheusRules: TargetDown, HighProbeLatency, HighErrorRate, PodCrashLooping
- [ ] Alertmanager → Telegram bot with `send_resolved: true` (alert + recovery)
- [ ] Secrets for the bot token via Sealed Secrets (nothing secret in Git)

**Done when:** adding a dead URL fires an alert, and removing it sends a recovery message.

## Phase 4 — Safe releases + runtime security
- [ ] Argo Rollouts; convert the Deployment to a Rollout (canary 20% → 50% → 100%)
- [ ] AnalysisTemplate on Prometheus error rate; abort above 5%
- [ ] Demo: set `errorRate: 0.3`, push, watch the canary roll back by itself
- [ ] Falco with a custom rule (shell in a container) → Alertmanager

## Phase 5 — AI incident summarizer
- [ ] `incident-summarizer` service receiving Alertmanager webhooks
- [ ] Gathers pod events, last 50 log lines, recent ArgoCD/Rollout changes, key metrics
- [ ] LLM writes "what broke, probable cause, next step"; posts to Telegram
- [ ] Rate limiting and caching so an alert storm doesn't cause 100 LLM calls

## Phase 6 — Polish
- [ ] Screenshots and architecture diagram in README
- [ ] 2-minute demo video: bad deploy → alert → AI summary → auto-rollback
- [ ] Measure alert-to-summary time and rollback time
- [ ] Resume, LinkedIn Projects/Featured, pin on GitHub

---

## Push to GitHub (once)

```bash
cd ~/opspilot
git init -b main
git add .
git commit -m "OpsPilot: app, Helm chart, Terraform, GitOps, CI"
# Create an empty public repo named "opspilot" on github.com first (no README), then:
git remote add origin https://github.com/rishabh30Gupta/opspilot.git
git push -u origin main
```

After the first CI run finishes: GitHub → your profile → **Packages** → `opspilot-uptime-checker` → **Package settings** → **Change visibility → Public**. The cluster pulls the image without credentials.

Also: repo **Settings → Actions → General → Workflow permissions → Read and write**, so CI can commit the new image tag.

## Troubleshooting
- **`*.localhost` doesn't open:** Chrome and Firefox resolve it automatically. For curl, add `-H 'Host: uptime.localhost'` to `http://localhost:8081`.
- **ArgoCD app stuck in `ImagePullBackOff`:** the GHCR package is still private, or CI hasn't pushed yet.
- **Terraform can't reach the cluster:** run `make cluster` first and check `kubectl config current-context` is `k3d-opspilot`.
- **Laptop gets slow:** `make down` deletes everything; `make up` brings it all back in about 5 minutes.
