resource "vsphere_tag_category" "terraform" {
  name             = "Terraform"
  cardinality      = "MULTIPLE"
  associable_types = ["VirtualMachine"]
}

locals {
  all_roles = distinct(flatten([
    for vm in var.vms : vm.roles
  ])) ++ ["vmware"]
}

resource "vsphere_tag" "role" {
  for_each    = toset(local.all_roles)
  name        = each.key
