
locals {
  images = {
    "buster"   = "Debian Buster"
    "bookworm" = "Debian Bookworm"
#    "trixie"   = "Debian Trixie"
  }
}

data "scaleway_instance_image" "images" {
  for_each = local.images
  name  = each.value
}


