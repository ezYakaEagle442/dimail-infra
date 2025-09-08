terraform {
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 3.3.0"
    }

    ovh = {
      source  = "ovh/ovh"
      version = "~> 2.7.0"
    }
  }

  required_version = ">= 1.5.3"
}
