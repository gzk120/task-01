# Migration Notes

My migration approach is incremental on purpose. The assignment mentions manually maintained infrastructure and Windows coexistence, which usually means there is already some operational fragility. I would not try to solve that with a one-shot rebuild.

For this exercise I used AWS primitives as the reference implementation even though the assignment mentions Hetzner. I consider that an implementation trade-off, not an architectural one: the migration sequence, GitOps shape, observability model, and Linux/Windows coexistence strategy stay the same across providers.

## Step 1: Get visibility before replacement

Before replacing systems, I would make sure I can answer:

- what exists
- who owns it
- what it depends on
- how critical it is
- how it is monitored
- how it is backed up

This step is not glamorous, but it prevents migration work from being based on guesswork.

## Step 2: Standardize the baseline

The first practical win is usually not Kubernetes. It is removing snowflakes.

I would start by standardizing:

- Linux OS baseline with Ansible
- patching windows
- SSH and admin access model
- logging agents
- node metrics exporters
- backup reporting

This is where existing manual hosts start becoming manageable even if they are not reprovisioned yet.

## Step 3: Build the new landing zone

For new workloads, I would provision a clean Linux-first landing zone with Terraform:

- private networking
- load balancer
- per-AZ outbound egress
- Linux worker pools
- shared firewall policy
- platform nodes for observability and GitOps
- shared object storage and node IAM for platform services such as Loki

That creates a place where new services can be deployed without inheriting all the old operational debt.

At that point I would establish a strict hand-off:

- Terraform provisions the platform foundation
- Terraform installs Argo CD and registers the initial GitOps Applications
- Terraform also creates the workload namespaces those Applications expect
- Terraform also provides the shared dependencies those Applications expect, such as object storage and node access to it
- Argo CD becomes the delivery path for monitoring, cluster add-ons, and applications
- Kubernetes changes stop being applied ad hoc and instead flow through the GitOps root

In a real IMAGO migration I would treat provider alignment as a separate workstream:

- keep the platform shape stable first
- express it concretely on the current target provider
- then replace provider-specific modules only when the operating model is already working

That is why this repository focuses more on repeatable structure and operating boundaries than on provider abstraction.

## Step 4: Move service layers before deep stateful dependencies

I would migrate in this order:

1. Web app
2. Media download service
3. Media search service API
4. Elasticsearch topology changes, only after the service layer is stable

This keeps the riskiest stateful migration later in the process.

## Linux and Windows During Transition

My rule would be:

- new workloads on Linux by default
- existing Windows workloads remain supported until there is a clear retirement or replacement path
- Windows gets observability, patching, and access control improvements immediately
- no new strategic platform dependency should be introduced on Windows unless there is a hard requirement

That keeps the direction clear without causing disruption for teams still depending on Windows-backed systems.

## Temporary Compromises I Would Accept

- keeping Elasticsearch outside Kubernetes initially
- keeping some legacy/manual nodes in Ansible inventory before they are fully rebuilt
- allowing a mixed deployment model during the transition
- using manual approval for infrastructure applies until platform maturity improves

## Where I Would Push for Standardization Early

- Terraform for new infrastructure
- Ansible for baseline host management
- a single ingress pattern
- a single observability stack
- Git-based change flow for infra and Kubernetes
- common service conventions: health checks, resource requests, dashboards, alerts

## First 90 Day Priorities If I Joined

If I joined IMAGO and had to improve the current setup incrementally, I would prioritize:

1. Inventory, visibility, and critical-path risk reduction
2. Central monitoring/logging across old and new systems
3. Terraform foundation for new cloud-side infrastructure
4. Ansible baseline for Linux and Windows
5. A clean deployment path for the three services
6. Search and storage modernization only after the service layer is stable

That sequence gives operational improvement quickly without making the platform less stable during modernization.
