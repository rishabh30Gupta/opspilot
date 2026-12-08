variable "kubeconfig_path" {
  description = "Kubeconfig that contains the k3d cluster."
  type        = string
  default     = "~/.kube/config"
}

variable "kube_context" {
  description = "Context of the local cluster (k3d prefixes the cluster name with 'k3d-')."
  type        = string
  default     = "k3d-opspilot"
}

variable "git_repo_url" {
  description = "Public Git repo ArgoCD watches. Push this project to GitHub first."
  type        = string
  default     = "https://github.com/rishabh30Gupta/opspilot.git"
}

variable "git_revision" {
  description = "Branch ArgoCD tracks."
  type        = string
  default     = "main"
}

variable "base_domain" {
  description = "Hostnames are <app>.<base_domain>. '*.localhost' resolves to 127.0.0.1 in browsers without any DNS setup."
  type        = string
  default     = "localhost"
}

variable "enable_gitops_root" {
  description = "Create the ArgoCD root app. Set false until the repo is pushed to GitHub."
  type        = bool
  default     = true
}

# Pinned chart versions: upgrades happen on purpose, in a PR.
variable "chart_versions" {
  description = "Helm chart versions."
  type        = map(string)
  default = {
    argo_cd               = "7.7.10"
    argocd_apps           = "2.0.2"
    kube_prometheus_stack = "66.3.1"
  }
}
