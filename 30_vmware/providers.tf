terraform {
  required_providers {
    vsphere = {
      source  = "hashicorp/vsphere"
      version = "2.4.0"
    }
  }
}

# configuration must not be put here
# see your env file
provider "vsphere" {
}
