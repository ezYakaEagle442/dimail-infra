locals {
  architecture = "mecol"
  regions      = [
    for region, name in var.regions:
      name
  ]
  images = {
    "bookworm" = "Debian 12"
  }
  public_ips = {
    for name, server in var.servers:
      name => data.openstack_networking_floatingip_v2.public_ips[name].address
  }

  private_ips = {
    for name, server in var.servers:
      name => cidrhost(data.openstack_networking_subnet_v2.backnet[var.regions[server.region]].cidr, server.private_ip_num)
  }

  servers = {
    for name, server in var.servers :
    name => {
      image = server.image
      size = server.size
      public_ip = local.public_ips[name]
      sql_server_id = can(server.sql_server_id) ? server.sql_server_id : ""
      api_sql = can(server.api_sql) ? server.api_sql : ""
      imap_sql = can(server.imap_sql) ? server.imap_sql : ""
      smtp_sql = can(server.smtp_sql) ? server.smtp_sql : ""
      ox_sql = can(server.ox_sql) ? server.ox_sql : ""
      backup_sql_src = can(server.backup_sql_src) ? server.backup_sql_src : []
      backup_mail_src = can(server.backup_mail_src) ? server.backup_mail_src : []
      ox_name = can(server.ox_name) ? server.ox_name : ""
      ox_store = can(server.ox_store) ? server.ox_store : ""
      ox_params = can(server.ox_params) ? server.ox_params : []
      hostname = server.hostname
      region = var.regions[server.region]
      roles = server.roles
      volumes = server.volumes
      ox8_clusters = join(",", [for name, cluster in var.ox8_clusters: name])
    }
  }

  attachments = distinct(flatten([
    for ser_name, server in local.servers : [
      for volume in server.volumes : {
        server_name = ser_name,
        volume_name = volume.name,
        region      = server.region,
      }
    ]
  ]))
}
