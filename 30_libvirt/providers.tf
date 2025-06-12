terraform {
  required_providers {
    libvirt = {
      source = "dmacvicar/libvirt"
      version = "0.7.6"
    }
  }

  backend "local" {
    path = "libvirt.tfstate"
  }
}
