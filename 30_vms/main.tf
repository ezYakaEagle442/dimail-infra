resource "openstack_compute_instance_v2" "vm" {
  for_each        = local.servers
  name            = each.key
  region          = each.value.region
  image_id        = data.openstack_images_image_v2.debian["${each.value.image}-${each.value.region}"].id
  flavor_id       = data.openstack_compute_flavor_v2.size["${each.value.size}-${each.value.region}"].id
  key_pair        = [for key in openstack_compute_keypair_v2.authorized_key : key.name if key.region == each.value.region][0]
  security_groups = [
     for sg_name in local.sgnames_for_server[each.key]:
       openstack_compute_secgroup_v2.secgroup["${sg_name}-${each.value.region}"].name
#    openstack_compute_secgroup_v2.vm_secgroup["chose-for-all-{region}"]
#    for r in each.value.roles : openstack_compute_secgroup_v2.vm_secgroup["${r}-${each.value.region}"].name if length(local.vm_secgroup_rules[r]) != 0
#    openstack_compute_secgroup_v2.vm_secgroup["chose-for-{kube}"] if control_plane
#    openstack_compute_secgroup_v2.vm_secgroup["chose-for-{each.value.control_plane}"] if worker
  ]

  metadata = merge({
    "hostname"             = "${each.value.hostname}"
    "ssh"                  = "${each.value.hostname}.${var.host_domain}"
    "priv_fqdn"            = "${each.value.hostname}.priv.${var.host_domain}"
    "ovh-monthly-instance" = "${var.env_name}" == "prod" ? 1 : 0
    "roles"                = join(",",each.value.roles)
    "sql_server_id"        = can(each.value.sql_server_id) ? each.value.sql_server_id : null
    "api_sql"              = can(each.value.api_sql) ? each.value.api_sql : null
    "imap_sql"             = can(each.value.imap_sql) ? each.value.imap_sql : null
    "smtp_sql"             = can(each.value.smtp_sql) ? each.value.smtp_sql : null
    "ox8_clusters"         = contains(each.value.roles,"webfront") ? join(",", [for name, cluster in var.ox8_clusters: name]) : ""
  },
  contains(each.value.roles, "backup_sql") ? {
    "backup_sql_src" : join(",", each.value.backup_sql_src),
  } : {
    "backup_sql_src" : "",
  },
  contains(each.value.roles, "backup_mail") ? {
    "backup_mail_src" : join(",",each.value.backup_mail_src)
  } : {
    "backup_mail_src" : "",
  },
  contains(each.value.roles, "ox") ? {
    "ox_sql" : each.value.ox_sql,
    "ox_name" : each.value.ox_name,
    "ox_store" : each.value.ox_store,
    "ox_params" : join(",", each.value.ox_params),
  } : {},
  {
    for ox8_name, cluster in var.ox8_clusters:
      "${ox8_name}_access" => "external"
  }, {
    for volume in each.value.volumes:
      "mount_${openstack_blockstorage_volume_v3.volumes[volume.name].id}" => volume.mount
  })
  user_data = <<EOF
#cloud-config
ssh_pwauth: false # disable password authentication
disable_root: true # disable root login
hostname: ${each.value.hostname}
fqdn: "${each.value.hostname}.${var.host_domain}"
prefer_fqdn_over_hostname: true
ssh_authorized_keys:%{for name, ssh_public_key in local.ssh_authorized_keys}
- ${ssh_public_key}
%{endfor}

EOF

  tags = concat([for r in each.value.roles : "rle-${r}"], ["archi-${local.architecture}", "env-${var.env_name}"])
  network {
    port = openstack_networking_port_v2.frontnet[each.key].id
  }

  lifecycle {
    ignore_changes = [
      user_data,
      image_id,
      key_pair,
      network,
    ]
  }

  depends_on = [
    openstack_networking_port_v2.frontnet
  ]
}
