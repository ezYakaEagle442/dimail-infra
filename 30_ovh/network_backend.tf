#### Network interfaces for the Private network

resource "openstack_networking_port_v2" "backnet" {
  for_each = local.servers

  name   = "${each.key}-private-port"
  region = each.value.region
  network_id     = module.private_network["backend-network"].network[each.value.region].id
  admin_state_up = "true"

  fixed_ip {
    subnet_id = module.private_network["backend-network"].subnet[each.value.region].id
    ip_address = local.server_private_ip[each.key]
  }

  security_group_ids = [
    for sg_name in local.sgnames_for_server[each.key]:
    openstack_networking_secgroup_v2.secgroup["${sg_name}-${each.value.region}"].id
    # openstack_compute_secgroup_v2.secgroup["${sg_name}-${each.value.region}"].id
  ]
}

#### Attach the inter-region network port to the VMs

resource "openstack_compute_interface_attach_v2" "backnet" {
  for_each = local.servers

  region      = each.value.region
  instance_id = openstack_compute_instance_v2.vm[each.key].id
  port_id     = openstack_networking_port_v2.backnet[each.key].id
}

