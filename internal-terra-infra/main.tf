# ── VPC ──────────────────────────────────────────────────────────────────────

resource "aws_vpc" "this" {
  cidr_block           = var.network_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags                 = merge(local.tags, { Name = var.project_name })
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = merge(local.tags, { Name = "${var.project_name}-igw" })
}

# ── Subnets ───────────────────────────────────────────────────────────────────

resource "aws_subnet" "edge" {
  count             = length(var.availability_zones)
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.edge_subnet, 2, count.index)
  availability_zone = var.availability_zones[count.index]
  tags              = merge(local.tags, { Name = "${var.project_name}-edge-${count.index}" })
}

resource "aws_subnet" "app" {
  count             = length(var.availability_zones)
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.app_subnet, 2, count.index)
  availability_zone = var.availability_zones[count.index]
  tags              = merge(local.tags, { Name = "${var.project_name}-app-${count.index}" })
}

resource "aws_subnet" "platform" {
  count             = length(var.availability_zones)
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.platform_subnet, 2, count.index)
  availability_zone = var.availability_zones[count.index]
  tags              = merge(local.tags, { Name = "${var.project_name}-platform-${count.index}" })
}

# ── Routing ───────────────────────────────────────────────────────────────────

resource "aws_eip" "nat" {
  count      = length(var.availability_zones)
  domain     = "vpc"
  tags       = merge(local.tags, { Name = "${var.project_name}-nat-${count.index}" })
  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  count         = length(var.availability_zones)
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.edge[count.index].id
  tags          = merge(local.tags, { Name = "${var.project_name}-nat-${count.index}" })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }
  tags = merge(local.tags, { Name = "${var.project_name}-public" })
}

resource "aws_route_table" "private" {
  count  = length(var.availability_zones)
  vpc_id = aws_vpc.this.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.this[count.index].id
  }
  tags = merge(local.tags, { Name = "${var.project_name}-private-${count.index}" })
}

resource "aws_route_table_association" "edge" {
  count          = length(aws_subnet.edge)
  subnet_id      = aws_subnet.edge[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "app" {
  count          = length(aws_subnet.app)
  subnet_id      = aws_subnet.app[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

resource "aws_route_table_association" "platform" {
  count          = length(aws_subnet.platform)
  subnet_id      = aws_subnet.platform[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# ── Security Groups ───────────────────────────────────────────────────────────

resource "aws_security_group" "edge" {
  name   = "${var.project_name}-edge"
  vpc_id = aws_vpc.this.id

  ingress {
    description = "ingress-nginx NodePort HTTP via public NLB"
    from_port   = 30080
    to_port     = 30080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "ingress-nginx NodePort HTTPS via public NLB"
    from_port   = 30443
    to_port     = 30443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.admin_cidrs
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-edge" })
}

resource "aws_security_group" "internal" {
  name   = "${var.project_name}-internal"
  vpc_id = aws_vpc.this.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.admin_cidrs
  }
  ingress {
    description = "Kubernetes API"
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = [var.network_cidr]
  }
  ingress {
    description = "kubelet"
    from_port   = 10250
    to_port     = 10250
    protocol    = "tcp"
    cidr_blocks = [var.network_cidr]
  }
  ingress {
    description = "node_exporter"
    from_port   = 9100
    to_port     = 9100
    protocol    = "tcp"
    cidr_blocks = [var.network_cidr]
  }
  ingress {
    description = "Flannel VXLAN"
    from_port   = 8472
    to_port     = 8472
    protocol    = "udp"
    cidr_blocks = [var.network_cidr]
  }
  ingress {
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [var.network_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-internal" })
}

# ── Load Balancer ─────────────────────────────────────────────────────────────

resource "aws_lb" "this" {
  name               = var.project_name
  internal           = false
  load_balancer_type = "network"
  subnets            = aws_subnet.edge[*].id
  tags               = local.tags
}

resource "aws_lb_target_group" "http" {
  name              = "${var.project_name}-http"
  port              = 30080
  protocol          = "TCP"
  vpc_id            = aws_vpc.this.id
  proxy_protocol_v2 = true
  health_check {
    protocol = "TCP"
    port     = "traffic-port"
  }
}

resource "aws_lb_target_group" "https" {
  name              = "${var.project_name}-https"
  port              = 30443
  protocol          = "TCP"
  vpc_id            = aws_vpc.this.id
  proxy_protocol_v2 = true
  health_check {
    protocol = "TCP"
    port     = "traffic-port"
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "TCP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.http.arn
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.this.arn
  port              = 443
  protocol          = "TCP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.https.arn
  }
}

resource "aws_lb_target_group_attachment" "http" {
  count            = length(local.edge_ids)
  target_group_arn = aws_lb_target_group.http.arn
  target_id        = local.edge_ids[count.index]
  port             = 30080
}

resource "aws_lb_target_group_attachment" "https" {
  count            = length(local.edge_ids)
  target_group_arn = aws_lb_target_group.https.arn
  target_id        = local.edge_ids[count.index]
  port             = 30443
}

# ── Cluster ───────────────────────────────────────────────────────────────────

locals {
  # Splat safely resolves to [] when deploy_cluster = false (count = 0).
  edge_ids = flatten(module.cluster[*].edge_ids)
}

module "cluster" {
  count  = var.deploy_cluster ? 1 : 0
  source = "./cluster"

  cluster_name                = var.project_name
  iam_instance_profile_name   = aws_iam_instance_profile.node.name
  internal_security_group_id  = aws_security_group.internal.id
  edge_security_group_id      = aws_security_group.edge.id
  platform_subnet_ids         = aws_subnet.platform[*].id
  app_subnet_ids              = aws_subnet.app[*].id
  edge_subnet_ids             = aws_subnet.edge[*].id
  key_pair_name               = var.key_pair_name
  control_plane_count         = var.control_plane_count
  worker_count                = var.worker_count
  edge_count                  = var.edge_count
  control_plane_instance_type = var.control_plane_instance_type
  worker_instance_type        = var.worker_instance_type
  edge_instance_type          = var.edge_instance_type
}

module "argocd" {
  source = "./argocd"

  enable_bootstrap            = var.deploy_cluster
  chart_version               = var.argocd_chart_version
  domain                      = var.argocd_domain
  cluster_issuer              = var.argocd_cluster_issuer
  gitops_repo_url             = var.gitops_repo_url
  gitops_target_revision      = var.gitops_target_revision
  cert_manager_chart_version  = var.cert_manager_chart_version
  ingress_nginx_chart_version = var.ingress_nginx_chart_version
  monitoring_path             = "internal-gitops/monitoring"
  letsencrypt_path            = "internal-gitops/monitoring/letsencrypt-resources"
  applications_path           = "internal-gitops/apps"
  applications_name           = "applications"
  application_namespaces      = ["imago-web", "imago-search", "imago-download"]
}
