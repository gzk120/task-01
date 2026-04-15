output "namespace" {
  description = "Kubernetes namespace Argo CD is installed into."
  value       = "argocd"
}

output "server_url" {
  description = "Argo CD server URL derived from the configured domain."
  value       = "https://${var.domain}"
}

output "application_names" {
  description = "Argo CD Applications seeded by Terraform."
  value = {
    cert_manager  = var.enable_bootstrap ? "cert-manager" : null
    ingress_nginx = var.enable_bootstrap ? "ingress-nginx" : null
    letsencrypt   = var.enable_bootstrap ? "letsencrypt" : null
    monitoring    = var.enable_bootstrap ? "platform-monitoring" : null
    apps          = var.enable_bootstrap ? var.applications_name : null
  }
}
