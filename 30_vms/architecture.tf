locals {
  architecture = "mecol"
  regions      = [
    for region, name in var.regions:
      name
  ]
  images = {
    "bookworm" = "Debian 12"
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
