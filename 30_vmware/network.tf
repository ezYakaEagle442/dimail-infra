data "vsphere_network" "networks" {
  for_each      = var.networks
  name          = each.value.name
  datacenter_id = data.vsphere_datacenter.dc.id
}