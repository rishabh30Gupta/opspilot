locals {
  # Platform namespaces only. App namespaces (e.g. "opspilot") are created by
  # ArgoCD (CreateNamespace=true), so Terraform and ArgoCD never race for them.
  namespaces = ["argocd", "monitoring"]
  hosts = {
    argocd  = "argocd.${var.base_domain}"
    grafana = "grafana.${var.base_domain}"
    app     = "uptime.${var.base_domain}"
  }
}

resource "kubernetes_namespace" "ns" {
  for_each = toset(local.namespaces)

  metadata {
    name = each.value
    labels = {
      "app.kubernetes.io/part-of"    = "opspilot"
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

# ---------------------------------------------------------------------------
# Observability: Prometheus, Alertmanager, Grafana
# ---------------------------------------------------------------------------
resource "random_password" "grafana_admin" {
  length  = 20
  special = false
}

resource "helm_release" "kube_prometheus_stack" {
  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = var.chart_versions.kube_prometheus_stack
  namespace  = kubernetes_namespace.ns["monitoring"].metadata[0].name
  timeout    = 900

  values = [templatefile("${path.module}/values/kube-prometheus-stack.yaml.tftpl", {
    grafana_host = local.hosts.grafana
  })]

  set_sensitive {
    name  = "grafana.adminPassword"
    value = random_password.grafana_admin.result
  }
}

# ---------------------------------------------------------------------------
# GitOps: ArgoCD + the root "app of apps"
# ---------------------------------------------------------------------------
resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.chart_versions.argo_cd
  namespace  = kubernetes_namespace.ns["argocd"].metadata[0].name
  timeout    = 600

  values = [templatefile("${path.module}/values/argocd.yaml.tftpl", {
    argocd_host = local.hosts.argocd
  })]
}

# Installed through the argocd-apps chart (not kubernetes_manifest) so the first
# `terraform plan` works before ArgoCD's CRDs exist.
resource "helm_release" "gitops_root" {
  count = var.enable_gitops_root ? 1 : 0

  name       = "opspilot-root"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.chart_versions.argocd_apps
  namespace  = kubernetes_namespace.ns["argocd"].metadata[0].name

  values = [yamlencode({
    applications = {
      opspilot-root = {
        namespace = "argocd"
        project   = "default"
        source = {
          repoURL        = var.git_repo_url
          targetRevision = var.git_revision
          path           = "gitops/apps"
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = "argocd"
        }
        syncPolicy = {
          automated = { prune = true, selfHeal = true }
        }
      }
    }
  })]

  depends_on = [helm_release.argocd]
}
