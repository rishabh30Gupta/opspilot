SHELL := /bin/bash
APP        := uptime-checker
APP_DIR    := app/$(APP)
IMAGE      ?= ghcr.io/rishabh30gupta/opspilot-$(APP)
TAG        ?= dev
CLUSTER    := opspilot
NAMESPACE  := opspilot
TF_LOCAL   := infra/terraform/local
TF_OCI     := infra/terraform/oci

.PHONY: help check venv test lint image scan cluster cluster-delete deploy-local port-forward \
        platform-init platform-plan platform-apply platform-destroy up down urls passwords \
        tunnel-app tunnel-grafana helm-lint validate tf-fmt tf-validate \
        oci-init oci-plan oci-apply oci-destroy oci-kubeconfig

help: ## Show targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-16s\033[0m %s\n",$$1,$$2}'

# ---------------------------------------------------------------- setup
check: ## Verify all tools are installed
	@./scripts/check-prereqs.sh

venv: ## Create the app's Python virtualenv
	@test -d $(APP_DIR)/.venv || python3 -m venv $(APP_DIR)/.venv
	@$(APP_DIR)/.venv/bin/pip install -q -r $(APP_DIR)/requirements-dev.txt

# ---------------------------------------------------------------- app
test: venv ## Run unit tests
	cd $(APP_DIR) && .venv/bin/pytest -q

lint: venv ## Lint the app
	cd $(APP_DIR) && .venv/bin/ruff check .

image: ## Build the container image
	docker build -t $(IMAGE):$(TAG) $(APP_DIR)

scan: image ## Scan the image with Trivy
	trivy image --severity HIGH,CRITICAL --ignore-unfixed $(IMAGE):$(TAG)

# ---------------------------------------------------------------- local cluster (no cloud)
cluster: ## Create the local k3d cluster
	@k3d cluster list $(CLUSTER) >/dev/null 2>&1 && echo "cluster $(CLUSTER) already exists" || \
	  k3d cluster create --config local/k3d-cluster.yaml

cluster-delete: ## Delete the local k3d cluster
	k3d cluster delete $(CLUSTER)

platform-init: ## terraform init for the local platform
	terraform -chdir=$(TF_LOCAL) init

platform-plan: ## Preview ArgoCD + Prometheus/Grafana changes
	terraform -chdir=$(TF_LOCAL) plan

platform-apply: ## Install ArgoCD + Prometheus/Grafana + GitOps root app
	terraform -chdir=$(TF_LOCAL) apply

platform-destroy: ## Remove the platform from the cluster
	terraform -chdir=$(TF_LOCAL) destroy

up: cluster platform-init platform-apply urls ## Everything: cluster + platform
down: ## Delete the cluster and forget Terraform state for it
	k3d cluster delete $(CLUSTER)
	rm -f $(TF_LOCAL)/terraform.tfstate $(TF_LOCAL)/terraform.tfstate.backup

urls: ## Print local URLs
	@terraform -chdir=$(TF_LOCAL) output urls

passwords: ## Print Grafana and ArgoCD admin passwords
	@echo -n "grafana admin: "; terraform -chdir=$(TF_LOCAL) output -raw grafana_admin_password; echo
	@echo -n "argocd  admin: "; kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo

deploy-local: image ## Without GitOps: build, import into k3d and install the chart directly
	k3d image import $(IMAGE):$(TAG) -c $(CLUSTER)
	helm upgrade --install $(APP) charts/$(APP) -n $(NAMESPACE) --create-namespace \
	  --set image.repository=$(IMAGE) --set image.tag=$(TAG) --set image.pullPolicy=Never --wait

port-forward: ## Open the app on http://localhost:8080
	kubectl -n $(NAMESPACE) port-forward svc/$(APP) 8080:80

# Free public HTTPS link through Cloudflare (no account, no card). URL changes each run.
tunnel-app: ## Public link to the app (Ctrl+C to stop)
	cloudflared tunnel --url http://localhost:8081 --http-host-header uptime.localhost

tunnel-grafana: ## Public link to Grafana (Ctrl+C to stop)
	cloudflared tunnel --url http://localhost:8081 --http-host-header grafana.localhost

# ---------------------------------------------------------------- checks
helm-lint: ## Lint and render the Helm chart
	helm lint charts/$(APP)
	helm template $(APP) charts/$(APP) -f gitops/values/$(APP).yaml >/dev/null

tf-fmt: ## terraform fmt check (both stacks)
	terraform fmt -check -recursive infra/terraform

tf-validate: ## terraform validate (both stacks, no credentials needed)
	@for d in $(TF_LOCAL) $(TF_OCI); do \
	  echo "validating $$d"; \
	  terraform -chdir=$$d init -backend=false -input=false >/dev/null && terraform -chdir=$$d validate || exit 1; \
	done

validate: test lint helm-lint tf-fmt tf-validate ## Run every local check

# ---------------------------------------------------------------- optional: Oracle Cloud (needs a card on file)
oci-init: ## terraform init (OCI)
	terraform -chdir=$(TF_OCI) init

oci-plan: ## terraform plan (OCI)
	terraform -chdir=$(TF_OCI) plan -out=tfplan

oci-apply: ## terraform apply (OCI)
	terraform -chdir=$(TF_OCI) apply tfplan

oci-destroy: ## Destroy OCI resources
	terraform -chdir=$(TF_OCI) destroy

oci-kubeconfig: ## Fetch the OCI VM's kubeconfig into ./kubeconfig-oci
	@IP=$$(terraform -chdir=$(TF_OCI) output -raw public_ip); \
	ssh -o StrictHostKeyChecking=accept-new ubuntu@$$IP 'sudo cat /etc/rancher/k3s/k3s.yaml' \
	  | sed "s/127.0.0.1/$$IP/" > kubeconfig-oci && chmod 600 kubeconfig-oci && \
	echo "Run: export KUBECONFIG=$$PWD/kubeconfig-oci && kubectl get nodes"
