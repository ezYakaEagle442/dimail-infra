
data "openstack_networking_floatingip_v2" "public_ips" {
  for_each = var.servers
  tags     = [ "archi-mecol", each.key ]
  region   = var.regions[each.value.region]
}

moved {
  from = openstack_networking_floatingip_v2.main_ip
  to   = openstack_networking_floatingip_v2.public_ips["ox-app"]
}

moved {
  from = openstack_networking_floatingip_v2.backup_ip
  to   = openstack_networking_floatingip_v2.public_ips["backup"]
}

moved {
  from = openstack_networking_floatingip_v2.monitor_ip
  to   = openstack_networking_floatingip_v2.public_ips["monitor"]
}

data "ovh_domain_zone" "tech_domain" {
  name = var.tech_domain
}

data "ovh_domain_zone" "host_domain" {
  name = var.host_domain
}

