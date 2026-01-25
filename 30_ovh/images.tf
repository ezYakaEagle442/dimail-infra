# Fetch all usefull images in all usefull regions
locals {
  images = {
    "bookworm" = "Debian 12"
  }

  ovh_images = merge([
    for server_name, server in local.servers:
      { "${server.image}-${server.region}" = {
          name = can(local.images[server.image]) ? local.images[server.image] : server.image
          region = server.region
        }
      }
  ]...)
}

data "openstack_images_image_v2" "debian" {
  for_each = local.ovh_images
  region      = each.value.region
  name        = each.value.name
  most_recent = true
}

