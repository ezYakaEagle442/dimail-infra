
locals {
  vol_types = {
    normal = 5000
    high-speed = 15000
  }
}

resource "scaleway_block_volume" "volumes" {
  for_each = var.volumes
  zone = var.regions[each.value.region]
  size_in_gb = each.value.size
  iops = local.vol_types[each.value.type]
  project_id = var.project_id
}
