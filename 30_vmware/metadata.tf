locals {
  # Extra role markers appended to every VM's role list inside the JSON
  # metadata payload (`local.vmware_metadata[*].roles`). `mecol` is the
  # operator-team marker; the env name groups VMs by deployment. Previously
  # also drove vSphere tag/CA-per-role resources — those have been removed in
  # favour of a single `dimail_metadata` custom attribute carrying this JSON.
  extra_role_tags = [var.env.name, "mecol"]

  vmware_metadata = {
    for name, server in var.servers : name => merge(
      local.metadata[name],
      {
        "roles" : toset(concat(server.roles, local.extra_role_tags)),
        "ip" : local.vm_network[name].dmz_ip_v4,
        "private_ip" : local.vm_network[name].priv1_ip_v4,
        # Expose block device attachments so inventory scripts can map guest /dev paths.
        # unit_number arithmetic mirrors hosts.tf and volumes.tf — keep in sync.
        "block_dev" : [
          for idx, vol in try(server.volumes, []) : {
            name        = vol.name
            vmdk_path   = vsphere_virtual_disk.volumes[vol.name].vmdk_path
            vmdk_id     = vsphere_virtual_disk.volumes[vol.name].id
            datastore   = data.vsphere_datastore.ds.name
            controller  = 0
            unit_number = 1 + length(try(server.local_volumes, [])) + idx
            mount       = try(vol.mount, null)
          }
        ]
      }
    )
  }
}
