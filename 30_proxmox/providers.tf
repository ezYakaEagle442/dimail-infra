terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.86.0"
    }
    ovh = {
      source  = "ovh/ovh"
      version = "~> 0.51.0"
    }
  }

  backend "local" {
    path     = "proxmox.tfstate"
  }
}

provider "proxmox" {
  endpoint  = "<redacted>"
  insecure = true
  api_token = "<redacted>"
  ssh {
    agent    = true
    username = "<redacted>"
  }
}

provider "ovh" {
  endpoint = "ovh-eu"
}

