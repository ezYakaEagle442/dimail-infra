resource "vsphere_virtual_disk" "volumes" {
  for_each = var.volumes
  # Provider expects datacenter and datastore visible names in vCenter.
  datacenter = data.vsphere_datacenter.dc.name
  # Use the datastore NAME and place files under a dedicated folder but
  # omit the bracketed datastore in the vmdk_path to test a different searchSpec
  # format (provider may infer datastore from the `datastore` attribute).
  datastore  = data.vsphere_datastore.ds.name
  # Create vmdks under a folder to avoid collisions and to make paths explicit.
  # No datastore bracket in path: provider should combine with `datastore`.
  vmdk_path = "dimail-volumes-${var.env.name}/${each.key}.vmdk"
  size      = each.value.size
  # If parent directories in the datastore path do not exist, allow the provider
  # to create them. This can avoid invalid searchSpec errors when the provider
  # needs to ensure the path exists.
  create_directories = true
  # eagerly_scrub    = false
  # create thin-provisioned disks. Controller type is set on the VM via `scsi_type`.
  type = "thin"
  lifecycle {
    # Protect independent datastore volumes from accidental removal when VMs are destroyed.
    prevent_destroy = true
  }
}

# does this still serve?
#output "volumes_datastore_path" {
#  value = { for k, v in var.volumes : k => "${data.vsphere_datastore.ds.name}:/dimail-volumes/${k}.vmdk" }
#}

# Per-server attachment info to help Ansible map guest devices to Terraform-created VMDKs.
# The `unit_number` matches the `unit_number` computed in `hosts.tf` dynamic disk block.
output "server_volume_attachments" {
  value = {
    for server_name, server in var.servers : server_name => [
      for idx, vol in try(server.volumes, []) : {
        name       = vol.name
        vmdk_path  = vsphere_virtual_disk.volumes[vol.name].vmdk_path
        vmdk_id    = vsphere_virtual_disk.volumes[vol.name].id
        datastore  = data.vsphere_datastore.ds.name
        controller = 0
        unit_number = 1 + length(try(server.local_volumes, [])) + idx
      }
    ]
  }
  description = "Map of server -> list of attached volumes with vmdk path, id, datastore, controller and unit_number. Use this in inventory to map to /dev/disk/by-path entries."
}

resource "vsphere_virtual_disk" "virtual_disk" {
  for_each = var.volumes

  size               = each.value.size
  type               = contains(["thin", "eagerZeroedThick", "lazy"], lookup(each.value, "type", "")) ? lookup(each.value, "type", "thin") : "thin"
  vmdk_path          = "/${var.env.name}/${each.key}.vmdk"
  create_directories = true
  datacenter         = data.vsphere_datacenter.dc.name
  datastore          = data.vsphere_datastore.ds.name
}
