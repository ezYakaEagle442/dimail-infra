output "vsphere_datacenter_debug" {
  value = {
    name = data.vsphere_datacenter.dc.name
    id   = data.vsphere_datacenter.dc.id
  }
}

output "vsphere_datastore_debug" {
  value = {
    name = data.vsphere_datastore.ds.name
    id   = data.vsphere_datastore.ds.id
  }
}
