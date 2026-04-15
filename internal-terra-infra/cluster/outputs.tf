output "control_plane_private_ips" {
  value = aws_instance.control_plane[*].private_ip
}

output "worker_private_ips" {
  value = aws_instance.worker[*].private_ip
}

output "edge_ids" {
  value = aws_instance.edge[*].id
}

output "edge_public_ips" {
  value = aws_instance.edge[*].public_ip
}
