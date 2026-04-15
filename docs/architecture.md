# Architecture Notes

This is the target shape I would aim for, not a big-bang migration design.

For this repository I modeled the concrete cloud primitives on AWS so the Terraform could stay precise and reviewable in the exercise time box. The same shape maps back to the assignment context:

- AWS VPC and subnets map to Hetzner private networking
- AWS NLB plus edge nodes map to Hetzner Load Balancers plus ingress nodes
- AWS-backed object storage in Loki is a stand-in for whichever S3-compatible backend the platform standardizes on

## High-Level Diagram

```mermaid
flowchart LR
    U[Users / Clients] --> CDN[Optional CDN or WAF]
    CDN --> LB[Public Load Balancer]
    LB --> ING[Ingress Controllers]

    subgraph K8S[Kubernetes Platform]
        WEB[IMAGO Web App]
        SEARCH[Media Search Service]
        DOWNLOAD[Media Download Service]
        OBS[Prometheus / Loki / Grafana]
    end

    ING --> WEB
    WEB --> SEARCH
    WEB --> DOWNLOAD
    SEARCH --> ES[Elasticsearch Cluster]
    DOWNLOAD --> ORIGIN[Media Origin / Storage Gateway]

    subgraph LEGACY[Legacy Estate]
        WIN[Windows Systems]
        MANUAL[Manually Maintained Linux Hosts]
    end

    ORIGIN --> WIN
    ORIGIN --> MANUAL
    WIN --> OBS
    MANUAL --> OBS
    ES --> OBS
```

## Main Design Decisions

## 1. Kubernetes for service layers, not everything

I would use Kubernetes for the three main service layers because they are expected to evolve independently. That gives:

- separate deployment cadence
- horizontal scaling where it makes sense
- standard health checks and rollout controls
- a cleaner path to GitOps

I would not force every stateful dependency into the cluster immediately.

## 2. Elasticsearch on dedicated Linux nodes

Search is critical for this platform and the Elasticsearch layer is likely to be the most operationally sensitive part of the system.

For the first target state, I would place Elasticsearch on dedicated Linux nodes, most likely on bare metal for cost/performance and storage reasons. That keeps:

- disk and memory behavior more predictable
- failure domains clearer
- operational ownership simpler during the early migration

The search service itself can still run on Kubernetes and expose a stable API to the web app.

## 3. Separate worker pools by workload

I would not run everything on the same generic worker pool.

I would separate at least:

- general app nodes
- media download nodes
- platform/observability nodes

This gives better control over:

- noisy-neighbor impact
- egress-heavy download traffic
- placement and disruption budgets
- maintenance sequencing

## 4. Legacy Windows as a managed exception

The task explicitly mentions hybrid reality and Windows coexistence. I think the wrong move would be to pretend Windows can be removed immediately.

My approach would be:

- keep Windows outside Kubernetes
- manage it through Ansible/WinRM where possible
- make it visible through exporters, patching, and runbooks
- reduce dependency on it over time through service boundaries, not through forced rewrite pressure

## 5. Network model

At a minimum I would want:

- public ingress isolated from private service-to-service traffic
- private addressing between app tier, search tier, and management plane
- admin access through bastion or VPN
- tighter firewalling around Elasticsearch and storage integrations

I did not model every route or subnet in detail, but the Terraform layout shows the main structure I would start with.

In the code, ingress is wired as:

- a public network load balancer
- edge EC2 instances registered as instance targets
- ingress-nginx deployed as a `DaemonSet`
- ingress-nginx exposed on fixed NodePorts `30080` and `30443`
- private application and platform subnets behind the edge tier
- per-AZ NAT gateways for private outbound traffic

That keeps the external entry point simple while allowing the Kubernetes services to stay internal.

## 6. GitOps structure

I kept the GitOps flow explicit so reviewers can see the hand-off from infrastructure provisioning to Argo CD clearly:

- Terraform installs Argo CD through a dedicated `argocd` module
- the same module registers bootstrap Argo CD Applications for cert-manager, ingress-nginx, letsencrypt, platform monitoring, and workloads
- `platform-monitoring` points at `internal-gitops/monitoring`
- `applications` points at `internal-gitops/apps`
- Terraform pre-creates the workload namespaces before the workload root Application is synced
- `internal-gitops/monitoring` groups Loki, Prometheus, and promtail behind one `kustomization.yaml`
- `internal-gitops/monitoring/letsencrypt-resources` holds the ClusterIssuer manifest used by the separate `letsencrypt` bootstrap Application
- `internal-gitops/apps` groups the workload deployment paths behind one `kustomization.yaml`

That split keeps the bootstrap logic visible in Terraform while still letting Argo own all cluster-side delivery from Git paths.

## Operational Concerns I Would Treat As Day 1

- central logging for Linux and Windows
- node-level and service-level metrics
- alert routing with ownership
- standard rollout and rollback path
- patching baseline
- backup visibility for stateful systems

## Failure Domains

The main failure domains I would think about are:

- ingress / edge
- Kubernetes control plane
- application worker pool
- download worker pool
- Elasticsearch data nodes
- legacy storage or Windows dependencies

This is another reason I would keep search and legacy storage somewhat isolated at first. It makes failures easier to reason about and reduces the chance of one migration mistake affecting the whole platform.
