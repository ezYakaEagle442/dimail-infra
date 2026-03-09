// Create a compute-cluster affinity rule that keeps all VMs together when requested.
// This resource is conditional on `var.keep_hosts_together` so the default behavior
// (false) does not change existing deployments.

resource "vsphere_compute_cluster_vm_affinity_rule" "keep_together" {
  count = var.keep_hosts_together ? 1 : 0

  # the target compute cluster
  compute_cluster_id = data.vsphere_compute_cluster.cluster.id

  name = "Keep OX vms together"

  # collect IDs of all VMs created in this module
  virtual_machine_ids = [for k, vm in vsphere_virtual_machine.vm : vm.id]

  # note: provider-specific attributes (eg. enforce/enable) may exist depending
  # on provider version; this minimal configuration creates the rule and assigns
  # the VM set. Adjust as needed if your provider requires additional fields.
}
