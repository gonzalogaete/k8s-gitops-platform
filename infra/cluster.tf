resource "kind_cluster" "lab" {
  name            = "lab"
  wait_for_ready  = false
  kubeconfig_path = pathexpand("~/.kube/lab")

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    networking {
      disable_default_cni = true
      kube_proxy_mode     = "none"
    }

    node {
      role = "control-plane"
      extra_port_mappings {
        container_port = 30443 # NodePort del gateway
        host_port      = 8443
      }
    }
    node { role = "worker" }
    node { role = "worker" }
  }
}

resource "helm_release" "cilium" {
  name       = "cilium"
  repository = "https://helm.cilium.io"
  chart      = "cilium"
  version    = var.cilium_version
  namespace  = "kube-system"

  values = [yamlencode({
    kubeProxyReplacement = true
    k8sServiceHost       = "${kind_cluster.lab.name}-control-plane"
    k8sServicePort       = 6443
    ipam                 = { mode = "kubernetes" }
    hubble = {
      relay = { enabled = true }
      ui    = { enabled = true }
    }
  })]
}