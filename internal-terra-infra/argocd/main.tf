terraform {
  required_providers {
    helm = {
      source = "hashicorp/helm"
    }
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

locals {
  argocd_values = {
    global = {
      domain = var.domain
    }
    server = {
      ingress = {
        enabled          = true
        ingressClassName = "nginx"
        annotations = {
          "cert-manager.io/cluster-issuer" = var.cluster_issuer
        }
        tls = true
      }
    }
    configs = {
      params = {
        "server.insecure" = false
      }
    }
  }

  cert_manager_application = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = "cert-manager"
      namespace = "argocd"
      finalizers = [
        "resources-finalizer.argocd.argoproj.io",
      ]
    }
    spec = {
      project = "default"
      source = {
        repoURL        = "https://charts.jetstack.io"
        chart          = "cert-manager"
        targetRevision = var.cert_manager_chart_version
        helm = {
          valuesObject = {
            crds = {
              enabled = true
            }
            prometheus = {
              enabled = true
              servicemonitor = {
                enabled = true
              }
            }
          }
        }
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "cert-manager"
      }
      syncPolicy = {
        automated = {
          selfHeal = true
          prune    = true
        }
        syncOptions = [
          "CreateNamespace=true",
        ]
      }
    }
  }

  ingress_nginx_application = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = "ingress-nginx"
      namespace = "argocd"
      finalizers = [
        "resources-finalizer.argocd.argoproj.io",
      ]
    }
    spec = {
      project = "default"
      source = {
        repoURL        = "https://kubernetes.github.io/ingress-nginx"
        chart          = "ingress-nginx"
        targetRevision = var.ingress_nginx_chart_version
        helm = {
          valuesObject = {
            controller = {
              kind = "DaemonSet"
              config = {
                "use-proxy-protocol"    = "true"
                "use-forwarded-headers" = "true"
              }
              service = {
                type                  = "NodePort"
                externalTrafficPolicy = "Local"
                nodePorts = {
                  http  = "30080"
                  https = "30443"
                }
              }
              metrics = {
                enabled = true
                serviceMonitor = {
                  enabled = true
                }
              }
              podDisruptionBudget = {
                enabled      = true
                minAvailable = 1
              }
            }
          }
        }
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "ingress-nginx"
      }
      syncPolicy = {
        automated = {
          selfHeal = true
          prune    = true
        }
        syncOptions = [
          "CreateNamespace=true",
        ]
      }
    }
  }

  monitoring_application = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = "platform-monitoring"
      namespace = "argocd"
      finalizers = [
        "resources-finalizer.argocd.argoproj.io",
      ]
    }
    spec = {
      project = "default"
      source = {
        repoURL        = var.gitops_repo_url
        targetRevision = var.gitops_target_revision
        path           = var.monitoring_path
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "argocd"
      }
      syncPolicy = {
        automated = {
          selfHeal = true
          prune    = true
        }
        syncOptions = [
          "CreateNamespace=true",
        ]
      }
    }
  }

  letsencrypt_application = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = "letsencrypt"
      namespace = "argocd"
      finalizers = [
        "resources-finalizer.argocd.argoproj.io",
      ]
    }
    spec = {
      project = "default"
      source = {
        repoURL        = var.gitops_repo_url
        targetRevision = var.gitops_target_revision
        path           = var.letsencrypt_path
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "cert-manager"
      }
      syncPolicy = {
        automated = {
          selfHeal = true
          prune    = true
        }
        syncOptions = [
          "CreateNamespace=true",
        ]
      }
    }
  }

  applications_root = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = var.applications_name
      namespace = "argocd"
      finalizers = [
        "resources-finalizer.argocd.argoproj.io",
      ]
    }
    spec = {
      project = "default"
      source = {
        repoURL        = var.gitops_repo_url
        targetRevision = var.gitops_target_revision
        path           = var.applications_path
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "argocd"
      }
      syncPolicy = {
        automated = {
          selfHeal = true
          prune    = true
        }
        syncOptions = [
          "CreateNamespace=true",
        ]
      }
    }
  }
}

resource "helm_release" "argocd" {
  count = var.enable_bootstrap ? 1 : 0

  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  namespace        = "argocd"
  create_namespace = true
  wait             = true
  timeout          = 600

  values = [yamlencode(local.argocd_values)]
}

resource "kubernetes_manifest" "cert_manager_application" {
  count = var.enable_bootstrap ? 1 : 0

  manifest   = local.cert_manager_application
  depends_on = [helm_release.argocd]
}

resource "kubernetes_manifest" "ingress_nginx_application" {
  count = var.enable_bootstrap ? 1 : 0

  manifest   = local.ingress_nginx_application
  depends_on = [helm_release.argocd]
}

resource "kubernetes_manifest" "monitoring_application" {
  count = var.enable_bootstrap ? 1 : 0

  manifest   = local.monitoring_application
  depends_on = [helm_release.argocd]
}

resource "kubernetes_manifest" "letsencrypt_application" {
  count = var.enable_bootstrap ? 1 : 0

  manifest = local.letsencrypt_application
  # Depends on cert_manager_application so the cert-manager ArgoCD Application
  # exists before ArgoCD first attempts to apply the ClusterIssuer. ArgoCD will
  # retry the ClusterIssuer sync until cert-manager CRDs are available.
  depends_on = [helm_release.argocd, kubernetes_manifest.cert_manager_application]
}

resource "kubernetes_manifest" "application_namespace" {
  for_each = var.enable_bootstrap ? toset(var.application_namespaces) : toset([])

  manifest = {
    apiVersion = "v1"
    kind       = "Namespace"
    metadata = {
      name = each.value
    }
  }

  depends_on = [helm_release.argocd]
}

resource "kubernetes_manifest" "applications_root" {
  count = var.enable_bootstrap ? 1 : 0

  manifest = local.applications_root
  depends_on = [
    helm_release.argocd,
    kubernetes_manifest.monitoring_application,
    kubernetes_manifest.application_namespace,
  ]
}
