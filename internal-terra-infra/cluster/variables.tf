variable "cluster_name" {
  type = string
}

variable "iam_instance_profile_name" {
  type = string
}

variable "internal_security_group_id" {
  type = string
}

variable "edge_security_group_id" {
  type = string
}

variable "platform_subnet_ids" {
  type = list(string)
}

variable "app_subnet_ids" {
  type = list(string)
}

variable "edge_subnet_ids" {
  type = list(string)
}

variable "key_pair_name" {
  type = string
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
