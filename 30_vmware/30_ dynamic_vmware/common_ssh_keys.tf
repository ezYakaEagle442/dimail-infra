locals {
  ssh_authorized_keys = [for k, v in var.ssh_public_keys : v]
}