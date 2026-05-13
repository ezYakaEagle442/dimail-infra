// DRS affinity rules: VMs sharing the same (frontend, backend) network pair
// stay on the same host. Different pairs are independent.
// vSphere requires >=2 VMs per affinity rule, so single-VM pairs are skipped.

locals {
  vm_net_pair = { for n, _ in var.servers : n => "${local.vm_fe_key[n]}__${local.vm_be_key[n]}" }

  net_pair_members = {
    for pair in distinct(values(local.vm_net_pair)) :
    pair => [for n, p in local.vm_net_pair : n if p == pair]
  }

  net_pair_groups = {
    for pair, members in local.net_pair_members :
    pair => members if length(members) >= 2
  }
}

resource "vsphere_compute_cluster_vm_affinity_rule" "keep_together" {
  for_each = var.keep_hosts_together ? local.net_pair_groups : {}

  compute_cluster_id  = data.vsphere_compute_cluster.cluster.id
  name                = "${var.env.name}-keep-together-${each.key}"
  virtual_machine_ids = [for n in each.value : vsphere_virtual_machine.vm[n].id]
  enabled             = true
}
