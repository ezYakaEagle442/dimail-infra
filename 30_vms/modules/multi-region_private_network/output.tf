output "subnet" {
  value = openstack_networking_subnet_v2.multi-region_subnet
}

output "network" {
  value = data.openstack_networking_network_v2.multi-region_network
}
