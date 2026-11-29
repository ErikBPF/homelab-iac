terraform {
  required_version = ">= 1.6"

  required_providers {
    unifi = {
      source  = "registry.terraform.io/ErikBPF/unifi"
      version = "1.2.0-homelab.2"
    }
  }
}
