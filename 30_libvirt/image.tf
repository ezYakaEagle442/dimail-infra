locals {
  cloudinit_network_config = { for name, server in var.servers:
    name => templatefile(
      "${path.module}/network_static.cfg.tpl",
      {
          cidr = "${cidrhost(var.network_range, server.private_ip_num)}/24"
          gateway = cidrhost(var.network_range, 1)
      }
    )
  }
  userdata = local.common_userdata
}

// fetch the debian bookworm release image from their mirrors
resource "libvirt_volume" "os_image" {
  for_each = var.servers
  name = "os_image_${each.key}"
  pool = "default"
  source = "debian-bookworm.qcow2"
  format = "qcow2"
}

// Use CloudInit ISO to add ssh-key to the instance
resource "libvirt_cloudinit_disk" "commoninit" {
  for_each       = var.servers
  name           = "${each.key}-init.iso"
  pool           = "default"
  user_data      = data.template_cloudinit_config.config[each.key].rendered
  network_config = local.cloudinit_network_config[each.key]
}

data "template_cloudinit_config" "config" {
  for_each = var.servers
  gzip = false
  base64_encode = false
  part {
    filename = "init.cfg"
    content_type = "text/cloud-config"
    content = local.cloudinit_userdata[each.key]
  }
}
