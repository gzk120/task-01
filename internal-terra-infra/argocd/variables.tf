variable "enable_bootstrap" {
  type        = bool
  description = "When true, install Argo CD and seed GitOps Applications."
  default     = false
}

variable "chart_version" {
  type        = string
  description = "Argo CD Helm chart version."
  default     = "7.7.0"
}

variable "domain" {
  type        = string
  description = "Hostname for the Argo CD ingress."
  default     = "argocd.imago.internal"
}

variable "cluster_issuer" {
  type        = string
  description = "cert-manager ClusterIssuer used for Argo CD ingress."
  default     = "letsencrypt"
}

variable "gitops_repo_url" {
  type        = string
  description = "Repository URL Argo CD watches for GitOps content."
}

variable "gitops_target_revision" {
  type        = string
  description = "Git branch or tag Argo CD watches."
  default     = "main"
}

variable "cert_manager_chart_version" {
  type        = string
  description = "cert-manager Helm chart version."
  default     = "v1.16.2"
}

variable "ingress_nginx_chart_version" {
  type        = string
  description = "ingress-nginx Helm chart version."
  default     = "4.11.3"
}

variable "monitoring_path" {
  type        = string
  description = "GitOps path for the monitoring root Application."
}

variable "letsencrypt_path" {
  type        = string
  description = "GitOps path for the letsencrypt ClusterIssuer Application."
}

variable "applications_path" {
  type        = string
  description = "GitOps path for the workload root Application."
}

variable "applications_name" {
  type        = string
  description = "ArgoCD Application name for the workload root (must be unique per cluster)."
  default     = "applications"
}

variable "application_namespaces" {
  type        = list(string)
  description = "Workload namespaces Terraform creates before Argo CD syncs the workload root."
  default     = []
}
