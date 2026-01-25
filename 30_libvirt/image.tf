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

  cloudinit_user_data = { for name, server in var.servers:
    name => templatefile(
      "${path.module}/cloud_init.cfg.tpl",
      {
        hostname = name
        fqdn = "${name}.example.com"
        ssh_authorized_keys = jsonencode(local.ssh_authorized_keys)
      }
    )
  }   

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

# data "template_file" "user_data" {
#   for_each = var.servers
#   template = file("${path.module}/cloud_init.cfg.tpl")
#   vars = {
#     hostname = each.key
#     fqdn = "${each.key}.example.com"
#     public_key = file("${path.module}/ssh_key.pub")
#   }
# }

data "template_cloudinit_config" "config" {
  for_each = var.servers
  gzip = false
  base64_encode = false
  part {
    filename = "init.cfg"
    content_type = "text/cloud-config"
    content = local.cloudinit_user_data[each.key]
  }
}

# data "template_file" "network_config" {
#   for_each = var.servers
#   template = file("${path.module}/network_static.cfg.tpl")
#   vars = {
#     cidr = "${cidrhost(var.network_range, each.value.private_ip_num)}/24"
#     gateway = cidrhost(var.network_range, 1) 
#   }
# }
