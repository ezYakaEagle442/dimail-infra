
locals {
  images = {
    "buster"   = "Debian Buster"
    "bookworm" = "Debian Bookworm"
#    "trixie"   = "Debian Trixie"
  }
}

data "scaleway_instance_image" "images" {
  for_each = merge(flatten([
    for image_name, image in local.images: [
      for region_name, zone in var.regions: {
        "${image_name}-${region_name}" = {
          "image" = image,
          "zone"  = zone
        }
      }
    ]
  ])...)
  name  = each.value.image
  zone  = each.value.zone
}


