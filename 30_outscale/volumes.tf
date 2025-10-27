resource "outscale_volume" "volumes" {
  for_each       = var.volumes
  subregion_name = var.regions[each.value.region]
  size           = each.value.size
  volume_type    = each.value.type
  iops           = can(each.value.iops) ? each.value.iops : null
  dynamic "tags" {
    for_each = merge(var.global_tags, {
      Name = each.key
    })
    content {
      key   = tags.key
      value = tags.value
    }
  }
  # these 3 lines prevent destroying volumes, comment them only if you know exactly what you're doing
  #lifecycle {
  #  prevent_destroy = true
  #}
}

