terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.30, < 3.0"
    }
  }
}

provider "kubernetes" {
  config_path = "~/.kube/config"
}

locals {
  namespaces = [
    "argocd",
    "cicd",
    "llm-staging",
    "llm-prod",
    "metallb-system",
    "traefik",
    "monitoring",
    "local-path-storage",
  ]
}

resource "kubernetes_namespace_v1" "ns" {
  for_each = toset(local.namespaces)

  metadata {
    name = each.key
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [metadata[0].labels, metadata[0].annotations]
  }
}

resource "kubernetes_persistent_volume_claim_v1" "gitea_data" {
  metadata {
    name      = "gitea-shared-storage"
    namespace = "cicd"
  }
  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "local-path"
    resources {
      requests = {
        storage = "10Gi"
      }
    }
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [metadata[0].labels, metadata[0].annotations]
  }
}

resource "kubernetes_persistent_volume_claim_v1" "runner_data" {
  metadata {
    name      = "act-runner-data"
    namespace = "cicd"
  }
  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "local-path"
    resources {
      requests = {
        storage = "1Gi"
      }
    }
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [metadata[0].labels, metadata[0].annotations]
  }
}
