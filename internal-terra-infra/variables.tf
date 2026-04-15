variable "project_name" {
  type    = string
  default = "imago"
}

variable "region" {
  type    = string
  default = "eu-central-1"
}

variable "deploy_cluster" {
  type        = bool
  description = "When true, provision the Kubernetes cluster and bootstrap Argo CD on it."
  default     = false
}

variable "kubeconfig_path" {
  type        = string
  description = "Path to the kubeconfig for the cluster."
  default     = "~/.kube/config"
}

variable "kubeconfig_context" {
  type        = string
  description = "Kubeconfig context for the cluster. Empty string uses the current context."
  default     = ""
}

variable "gitops_repo_url" {
  type        = string
  description = "Repository URL Argo CD should watch for GitOps content."
  default     = "https://git.imago.internal/platform/platform-infra.git"
}

variable "gitops_target_revision" {
  type        = string
  description = "Git revision Argo CD should watch for GitOps content."
  default     = "main"
}

variable "argocd_chart_version" {
  type        = string
  description = "Argo CD Helm chart version used during bootstrap."
  default     = "7.7.0"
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

variable "argocd_domain" {
  type        = string
  description = "Hostname for the Argo CD ingress."
  default     = "argocd.imago.internal"
}

variable "argocd_cluster_issuer" {
  type        = string
  description = "cert-manager ClusterIssuer used for the Argo CD ingress."
  default     = "letsencrypt"
}

variable "container_repositories" {
  type        = list(string)
  description = "Shared service container repositories to create in ECR."
  default     = ["web-app", "media-search", "media-download"]
}

variable "availability_zones" {
  type    = list(string)
  default = ["eu-central-1a", "eu-central-1b", "eu-central-1c"]
}

variable "network_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "edge_subnet" {
  type        = string
  description = "Base CIDR split into per-AZ /26s for edge nodes."
  default     = "10.0.1.0/24"
}

variable "app_subnet" {
  type        = string
  description = "Base CIDR split into per-AZ /26s for app nodes."
  default     = "10.0.2.0/24"
}

variable "platform_subnet" {
  type        = string
  description = "Base CIDR split into per-AZ /26s for control plane nodes."
  default     = "10.0.3.0/24"
}

variable "admin_cidrs" {
  type        = list(string)
  description = "CIDRs allowed SSH access. Should be VPN or bastion IPs only."
}

variable "key_pair_name" {
  type        = string
  description = "Name of the AWS key pair to inject into nodes."
}

variable "control_plane_count" {
  type    = number
  default = 3
}

variable "worker_count" {
  type    = number
  default = 3
}

variable "edge_count" {
  type    = number
  default = 2
}

variable "control_plane_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "worker_instance_type" {
  type    = string
  default = "t3.large"
}

variable "edge_instance_type" {
  type    = string
  default = "t3.small"
}
