locals {
  vmware_metadata = {for name, server in var.servers :
    name => merge(
      local.metadata[name],
      {
        "roles": toset(concat(server.roles, [var.env.name, "mecol"])),
        "ip": local.vm_network[name].dmz_ip_v4,
        "public_ip": local.vm_network[name].dmz_ip_v4,
        "private_ip": local.vm_network[name].priv1_ip_v4,
        # Expose block device attachments so inventory scripts can map guest /dev paths.
        "block_dev": [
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
