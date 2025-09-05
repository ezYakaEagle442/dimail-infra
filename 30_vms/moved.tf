
moved {
  from = openstack_compute_floatingip_associate_v2.public_ip_association["ox-app"]
  to = openstack_compute_floatingip_associate_v2.public_ip_association["main"]
}

moved {
  from = openstack_compute_instance_v2.vm["ox-app"]
  to = openstack_compute_instance_v2.vm["main"]
}

moved {
  from = openstack_compute_interface_attach_v2.backnet["ox-app"]
  to = openstack_compute_interface_attach_v2.backnet["main"]
}

moved {
  from = openstack_compute_volume_attach_v2.volumes["ox-app--certificates"]
  to = openstack_compute_volume_attach_v2.volumes["main--certificates"]
}

moved {
  from = openstack_compute_volume_attach_v2.volumes["ox-app--logs"]
  to = openstack_compute_volume_attach_v2.volumes["main--logs"]
}

moved {
  from = openstack_compute_volume_attach_v2.volumes["ox-app--maildir"]
  to = openstack_compute_volume_attach_v2.volumes["main--maildir"]
}

moved {
  from = openstack_compute_volume_attach_v2.volumes["ox-app--mysql1"]
  to = openstack_compute_volume_attach_v2.volumes["main--mysql1"]
}

moved {
  from = openstack_networking_port_v2.backnet["ox-app"]
  to = openstack_networking_port_v2.backnet["main"]
}

moved {
  from = openstack_networking_port_v2.frontnet["ox-app"]
  to = openstack_networking_port_v2.frontnet["main"]
}

moved {
  from = ovh_domain_zone_record.priv_host_A["ox-app"]
  to = ovh_domain_zone_record.priv_host_A["main"]
}

moved {
  from = ovh_domain_zone_record.priv_smtp_A["ox-app"]
  to = ovh_domain_zone_record.priv_smtp_A["main"]
}

moved {
  from = ovh_domain_zone_record.priv_spam_A["ox-app"]
  to = ovh_domain_zone_record.priv_spam_A["main"]
}

moved {
  from = ovh_domain_zone_record.private_host_A["ox-app"]
  to = ovh_domain_zone_record.private_host_A["main"]
}

moved {
  from = module.public_ips["ox-app"].data.openstack_networking_network_v2.ip_pool_network
  to = module.public_ips["main"].data.openstack_networking_network_v2.ip_pool_network
}

moved {
  from = module.public_ips["ox-app"].data.ovh_domain_zone.dns_zone
  to = module.public_ips["main"].data.ovh_domain_zone.dns_zone
}

moved {
  from = module.public_ips["ox-app"].openstack_networking_floatingip_v2.ip
  to = module.public_ips["main"].openstack_networking_floatingip_v2.ip
}

moved {
  from = module.public_ips["ox-app"].ovh_domain_zone_record.dns_record
  to = module.public_ips["main"].ovh_domain_zone_record.dns_record
}

moved {
  from = module.public_ips["ox-app"].ovh_ip_reverse.reverse_ip
  to = module.public_ips["main"].ovh_ip_reverse.reverse_ip
}


