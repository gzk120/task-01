# IMAGO Infrastructure Assignment

This repository contains a scoped target-platform proposal for the IMAGO media delivery platform. I treated it as a time-boxed senior-platform exercise: enough implementation to make the operating model concrete, without pretending every dependency or migration edge case is solved.

The direction is straightforward:

- new Linux workloads go through Infrastructure as Code
- legacy and manual systems are pulled under visibility before replacement
- Kubernetes is the default platform for new stateless services
- Windows remains a managed exception during the transition, not an ignored one

## Important Implementation Note

The assignment context mentions Hetzner cloud and bare metal. In this repository I modeled the executable cloud foundation with AWS primitives instead. That was a deliberate trade-off to keep the Terraform concrete and reviewable inside the exercise window.

The architecture is still the same one I would use for IMAGO:

- private networking and segmented node pools
- a public load balancer in front of ingress nodes
- Kubernetes for service layers
- dedicated Linux nodes for Elasticsearch
- GitOps for cluster add-ons and workloads
- Ansible as the bridge across new Linux hosts and legacy Windows or manually maintained systems

In other words, this is an AWS-shaped reference implementation of a platform design that maps cleanly back to the Hetzner-based scenario.

## Assumptions

- The three business services are independent deployable units:
  - IMAGO Web App
  - Media Search Service
  - Media Download Service
- Elasticsearch is operationally sensitive enough that I would keep its data nodes outside Kubernetes initially.
- Media storage already exists and may include legacy or Windows-backed components, so I treat it as an integration boundary in the first phase.
- Linux is the default target platform for new workloads.
- Windows systems still exist and must remain supportable during the migration.
- In a fuller rollout I would keep production and non-production separate, but this repository intentionally models a single cluster to keep the implementation focused.

## Target Platform

- Kubernetes for the web app, media search API, and media download API
- Dedicated Linux nodes for Elasticsearch
- Terraform for the cloud network, EC2 node pools, and edge load-balancer wiring
- Ansible for Linux baselines, Windows coexistence, and pre-cluster host preparation
- Argo CD for GitOps reconciliation
- Prometheus, Alertmanager, Grafana, Loki, and exporters for observability

## Repository Layout

```text
assignment/
├── README.md
├── docs/
│   ├── architecture.md
│   └── migration.md
├── ansible/
│   ├── group_vars/
│   ├── inventory/
│   ├── playbooks/
│   └── README.md
├── internal-terra-infra/
│   ├── main.tf
│   ├── general.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── cluster/
│   └── argocd/
├── internal-gitops/
│   ├── apps/
│   ├── monitoring/
│   │   └── letsencrypt-resources/
│   ├── web-app/
│   ├── media-search/
│   └── media-download/
└── .gitlab-ci.yml
```

## What Is Actually Wired

### Infrastructure

[internal-terra-infra](internal-terra-infra) is the concrete cloud-side reference implementation.

- It provisions a VPC, public edge subnets, private app subnets, and private platform subnets.
- Edge nodes are spread across availability zones.
- Private app and platform subnets egress through per-AZ NAT gateways instead of a single shared NAT.
- The public NLB forwards to ingress-nginx NodePorts `30080` and `30443`.
- ingress-nginx is bootstrapped as a `DaemonSet`, which keeps those NodePort endpoints present on the NLB target nodes.
- Control-plane, worker, and edge instances use separate roles and hardened IMDSv2 metadata settings.
- `general.tf` owns the provider-level and shared resources, including ECR repositories, the Loki S3 bucket, and the shared EC2 instance profile used by the nodes to reach that bucket.
- [internal-terra-infra/main.tf](internal-terra-infra/main.tf) and [internal-terra-infra/argocd](internal-terra-infra/argocd) handle Argo CD installation and the initial Application registration from Git paths.

The main entry points are [internal-terra-infra/main.tf](internal-terra-infra/main.tf), [internal-terra-infra/general.tf](internal-terra-infra/general.tf), [internal-terra-infra/outputs.tf](internal-terra-infra/outputs.tf), and [internal-terra-infra/cluster/main.tf](internal-terra-infra/cluster/main.tf).

### Configuration Management

[ansible](ansible) covers the mixed-estate baseline.

- Linux hosts get baseline packages, timezone, persistent journald, SSH keys, and observability service enablement.
- Windows hosts get patching, WinRM service enforcement, and `windows_exporter`.
- Kubernetes prerequisite tuning is separated so it can be applied before cluster bootstrap.

Start with [ansible/README.md](ansible/README.md), then the playbooks in [ansible/playbooks](ansible/playbooks).

### GitOps

[internal-terra-infra/argocd](internal-terra-infra/argocd) installs Argo CD and seeds the initial Argo Applications:

- `cert-manager` and `ingress-nginx` are registered directly from Terraform
- `letsencrypt` points at [internal-gitops/monitoring/letsencrypt-resources](internal-gitops/monitoring/letsencrypt-resources)
- `platform-monitoring` points at [internal-gitops/monitoring](internal-gitops/monitoring)
- `applications` points at [internal-gitops/apps](internal-gitops/apps)
- Terraform pre-creates the workload namespaces before Argo CD syncs the workload root

[internal-gitops](internal-gitops) contains:

- observability Applications under `monitoring/` for Loki, Prometheus (with Grafana and Alertmanager bundled via `kube-prometheus-stack`), and Promtail
- Let's Encrypt issuer manifests under `monitoring/letsencrypt-resources/`
- base and deployment manifests for `web-app`, `media-search`, and `media-download`, each with network policies enforcing default-deny and per-service egress rules
- one workload root kustomization under `apps/` that aggregates the three deployment paths directly

## Review Order

1. Read this README for scope, assumptions, and trade-offs.
2. Read [docs/architecture.md](docs/architecture.md) for the target-platform shape.
3. Read [docs/migration.md](docs/migration.md) for the incremental migration strategy.
4. Review [internal-terra-infra/main.tf](internal-terra-infra/main.tf), [internal-terra-infra/general.tf](internal-terra-infra/general.tf), and [internal-terra-infra/cluster/main.tf](internal-terra-infra/cluster/main.tf) for the infrastructure and Argo CD layer.
5. Review [internal-terra-infra/argocd](internal-terra-infra/argocd) for the Argo CD bootstrap, ingress, cert-manager, and Application registration logic.
6. Review [internal-gitops/monitoring](internal-gitops/monitoring) for observability Applications and issuer resources.
7. Review [internal-gitops/apps](internal-gitops/apps) and the service deployment paths under [internal-gitops](internal-gitops) for workload delivery.
8. Review [ansible/playbooks](ansible/playbooks) for Linux and Windows baseline management.
9. Review [.gitlab-ci.yml](.gitlab-ci.yml) for the validation and deployment flow.

## CI/CD Approach

I used GitLab CI syntax because it suits private infrastructure and self-hosted runners, but the same model would translate to GitHub Actions or another CI system.

The current pipeline does four things:

- checks Terraform formatting and validates the Terraform root under `internal-terra-infra`
- runs `ansible-lint` against the playbooks
- validates the Kubernetes and Argo manifests from `internal-gitops`
- keeps infrastructure apply and Argo sync as manual protected steps

The Argo sync job assumes standard Argo CD CI variables such as `ARGOCD_SERVER` and `ARGOCD_AUTH_TOKEN` are provided by the runner environment.

## Trade-offs

- I kept Elasticsearch outside Kubernetes for the first target state.
- I used AWS as the concrete Terraform reference instead of building a provider-abstraction layer or a partial Hetzner module set.
- I modeled cluster add-ons and workloads via Argo CD Applications, but I did not fully implement cluster bootstrap tooling such as Kubespray or image-based node provisioning.
- Loki uses a shared EC2 instance profile for S3 access in this repo; I did not implement a finer-grained workload identity path.
- The workload manifests still use placeholder image references; in a real setup the CI pipeline would publish to the Terraform-managed ECR repositories and update deployment tags from there.
- I kept secrets out of Git and treated external secret delivery as an integration point rather than trying to fake a production-grade secret flow in static YAML.

## What I Would Extend With More Time

- a fuller cluster bootstrap path, including node labels and taints for dedicated pools
- a stronger secret-management flow such as External Secrets, SOPS, or Vault
- backup and disaster-recovery runbooks with validation
- admission policies and image-signing controls
- a reusable pattern for additional environments when the operating model needs them
- a richer Elasticsearch topology and snapshot automation

## Scope Note

This is not meant to be a production-ready environment or a turnkey deployment. It is meant to show the structure, migration priorities, and operational trade-offs I would use in a real role.
