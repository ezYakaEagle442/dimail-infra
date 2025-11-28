# SDN Zone (Simple) - Second zone for demonstration
resource "proxmox_virtual_environment_sdn_zone_simple" "region" {
  for_each = var.regions
  id    = each.key
  nodes = ["proxmox"]
  mtu   = 1500

  depends_on = [
    proxmox_virtual_environment_sdn_applier.finalizer
  ]
}

# SDN VNet - Basic vnet
resource "proxmox_virtual_environment_sdn_vnet" "virtual_network" {
  for_each = var.networks
  id   = each.key
  zone = proxmox_virtual_environment_sdn_zone_simple.region[each.value.region].id

  depends_on = [
    proxmox_virtual_environment_sdn_applier.finalizer
  ]
}

# One subnet for each network
resource "proxmox_virtual_environment_sdn_subnet" "sub_network" {
  for_each = var.networks
  cidr    = each.value.ip_range
  vnet    = proxmox_virtual_environment_sdn_vnet.virtual_network[each.value.region].id
  gateway = "${trimsuffix(each.value.ip_range, ".0/24")}.1"

  depends_on = [
    proxmox_virtual_environment_sdn_applier.finalizer
  ]
}
resource "proxmox_virtual_environment_sdn_applier" "finalizer" {
}
