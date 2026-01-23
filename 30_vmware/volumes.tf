
resource "vsphere_virtual_disk" "virtual_disk" {
  foreach = var.volumes

  size               = each.value.size
  type               = each.value.type
  vmdk_path          = "/${var.env_name}/${each.key}.vmdk"
  create_directories = true
  datacenter         = data.vsphere_datacenter.dc.name
  datastore          = data.vsphere_datastore.ds.name
}
