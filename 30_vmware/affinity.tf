// DRS affinity rule keeping all VMs of this env on the same host.
// Conditional on `var.keep_hosts_together` (default false).

resource "vsphere_compute_cluster_vm_affinity_rule" "keep_together" {
  count = var.keep_hosts_together ? 1 : 0

  compute_cluster_id  = data.vsphere_compute_cluster.cluster.id
  name                = "${var.env.name}-keep-together"
  virtual_machine_ids = [for k, vm in vsphere_virtual_machine.vm : vm.id]
}
