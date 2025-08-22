
resource "openstack_blockstorage_volume_v3" "volumes" {
  for_each             = var.volumes
  name                 = each.key
  size                 = each.value.size
  region               = var.regions[each.value.region]
  volume_type          = can(each.value.type) ? each.value.type : "classic"
  enable_online_resize = true
}

resource "openstack_compute_volume_attach_v2" "volumes" {
  for_each    = { for att in local.attachments : "${att.server_name}--${att.volume_name}" => att }
  instance_id = openstack_compute_instance_v2.vm["${each.value.server_name}"].id
  volume_id   = openstack_blockstorage_volume_v3.volumes["${each.value.volume_name}"].id
  region      = each.value.region
}
