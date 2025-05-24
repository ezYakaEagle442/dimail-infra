
data "openstack_networking_floatingip_v2" "main_ip" {
  tags   = ["srv-main_server", "archi-mecol", "${var.env_name}"]
  region = var.regions["main"]
}

data "openstack_networking_floatingip_v2" "backup_ip" {
  tags   = ["srv-backup_server", "archi-mecol", "${var.env_name}"]
  region = var.regions["backup"]
}

data "openstack_networking_floatingip_v2" "monitor_ip" {
  tags   = ["srv-monitor", "archi-mecol", "${var.env_name}"]
  region = var.regions["main"]
}

#data "openstack_networking_floatingip_v2" "other_ip" {
#  tags   = ["srv-other", "archi-mecol", "${var.env_name}"]
#  region = var.regions["main"]
#}
#
#data "openstack_networking_floatingip_v2" "mailfront_ip" {
#  tags   = ["srv-mailfront", "archi-mecol", "${var.env_name}"]
#  region = var.regions["main"]
#}
#
#data "openstack_networking_floatingip_v2" "backup2_ip" {
#  tags   = ["srv-backup2", "archi-mecol", "${var.env_name}"]
#  region = var.regions["backup"]
#}

data "ovh_domain_zone" "tech_domain" {
  name = var.tech_domain
}

data "ovh_domain_zone" "host_domain" {
  name = var.host_domain
}

