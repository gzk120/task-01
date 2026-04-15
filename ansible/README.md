# Ansible Notes

I used Ansible here for two reasons:

1. host baseline and operational consistency across Linux nodes
2. pragmatic support for legacy/manual systems, including Windows

This is an important part of the design. In environments that are only partially automated, I usually do not try to solve everything with Terraform immediately. Ansible is the bridge that helps remove snowflakes while the platform is still mixed.

## What These Playbooks Show

- Linux baseline hardening and observability hooks
- Windows coexistence with WinRM and `windows_exporter`
- a simple inventory layout that separates new platform nodes from legacy systems

I did not fully model Kubernetes cluster bootstrap logic in this exercise. In a real implementation I would either:

- use Kubespray to bootstrap and upgrade the cluster, or
- use an image-based approach and keep Ansible focused on host baselines

If I extended this further, the bootstrap layer would also be the right place to codify node labels and taints for dedicated edge, platform, and download pools.

The main point here is that both new and old systems become manageable through the same operational workflow.
