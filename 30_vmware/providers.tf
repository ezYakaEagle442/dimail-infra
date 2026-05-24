terraform {
  required_providers {
    vsphere = {
      #source  = "hashicorp/vsphere"
      #version = "2.4.0"
      source  = "vmware/vsphere"
      version = "2.15.0"
    }
    gandi = {
      source  = "go-gandi/gandi"
      # version can be pinned by the operator if desired
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.1"
    }
  }
}

# configuration must not be put here
# see your env file
provider "vsphere" {
}

# Optional Gandi provider configuration. The provider will be present
# but only used when `var.dns_provider == "gandi"` (resources guarded).
provider "gandi" {
  # Prefer the Personal Access Token variable; fall back to legacy api_key if set
  personal_access_token = var.gandi_personal_access_token != "" ? var.gandi_personal_access_token : var.gandi_api_key
}

# Local provider for writing generated files from Terraform
provider "local" {
}
