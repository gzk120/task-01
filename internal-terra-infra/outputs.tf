output "load_balancer_dns" {
  description = "NLB DNS name — point your wildcard CNAME here."
  value       = aws_lb.this.dns_name
}

output "control_plane_private_ips" {
  description = "Private IPs of control plane nodes for Kubernetes bootstrap."
  value       = var.deploy_cluster ? module.cluster[0].control_plane_private_ips : []
}

output "edge_public_ips" {
  description = "Public IPs of edge nodes."
  value       = var.deploy_cluster ? module.cluster[0].edge_public_ips : []
}

output "container_registry_names" {
  description = "ECR repository names keyed by service."
  value = {
    for name, repo in aws_ecr_repository.service : name => repo.name
  }
}

output "container_registry_urls" {
  description = "ECR repository URLs keyed by service."
  value = {
    for name, repo in aws_ecr_repository.service : name => repo.repository_url
  }
}

output "loki_bucket_name" {
  description = "S3 bucket backing Loki object storage."
  value       = aws_s3_bucket.loki.bucket
}

output "argocd_server_url" {
  description = "Argo CD server URL."
  value       = var.deploy_cluster ? module.argocd[0].server_url : null
}

output "argocd_application_names" {
  description = "Argo CD Applications seeded by Terraform."
  value       = var.deploy_cluster ? module.argocd[0].application_names : null
}
