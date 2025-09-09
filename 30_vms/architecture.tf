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
      name => module.public_ips[name].ip
  }

  private_ips = {
    for name, server in var.servers:
      name => cidrhost(module.private_network["backend-network"].subnet[var.regions[server.region]].cidr, server.private_ip_num)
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
