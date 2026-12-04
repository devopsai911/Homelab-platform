import {
  for_each = toset(local.namespaces)
  to       = kubernetes_namespace_v1.ns[each.key]
  id       = each.key
}

import {
  to = kubernetes_persistent_volume_claim_v1.gitea_data
  id = "cicd/gitea-shared-storage"
}

import {
  to = kubernetes_persistent_volume_claim_v1.runner_data
  id = "cicd/act-runner-data"
}
