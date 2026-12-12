terraform{
    required_version = ">= 1.10"
    required_providers {
        kind = { source = "tehcyx/kind" }
        helm = { source = "hashicorp/helm" }
    }
}

provider "helm" {
    kubernetes = {
        host = kind_cluster.lab.endpoint
        cluster_ca_certificate = kind_cluster.lab.cluster_ca_certificate
        client_certificate = kind_cluster.lab.client_certificate
        client_key = kind_cluster.lab.client_key
    }
}