output "urls" {
  description = "Local URLs (through the k3d load balancer on port 8081)."
  value = {
    argocd  = "http://${local.hosts.argocd}:8081"
    grafana = "http://${local.hosts.grafana}:8081"
    app     = "http://${local.hosts.app}:8081/status"
  }
}

output "grafana_admin_password" {
  description = "Grafana 'admin' password. Show it with: terraform output -raw grafana_admin_password"
  value       = random_password.grafana_admin.result
  sensitive   = true
}

output "argocd_password_command" {
  description = "Prints the initial ArgoCD 'admin' password."
  value       = "kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo"
}
