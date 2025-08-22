locals {
  volume_links = merge([
    for server_name, server in var.servers:
    {
      for volume in server.volumes:
        "${volume.name}" => {
          vm_id = outscale_vm.hosts[server_name].id
          volume_id = outscale_volume.volumes[volume.name].id
          device_name = volume.device
        }
    }
  ]...)
}

resource "outscale_volume_link" "volumes_link01" {
  for_each    = local.volume_links
  device_name = each.value.device_name
  volume_id   = each.value.volume_id
  vm_id       = each.value.vm_id
}

