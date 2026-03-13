locals {
  server_public_ip = {
    for name, server in var.servers:
    name => null
  }
}

resource "libvirt_network" "dimail" {
  name = "dimail"
  domain = "example.com"
  mode = "nat"
  addresses = [var.network_range]
  # dhcp { 
  #   enabled = true
  # }
  dns {
    enabled = true
  }
  autostart = true
}

resource "libvirt_domain" "domain" {
  for_each = var.servers
  name = "${each.key}"
  memory = local.sizes[each.value.size].memory
  vcpu = local.sizes[each.value.size].vcpu
  cpu {
    mode = "host-model"
  }

  disk {
    volume_id = libvirt_volume.os_image[each.key].id
  }

  network_interface {
    network_id = libvirt_network.dimail.id
    wait_for_lease = false
  }

  cloudinit = libvirt_cloudinit_disk.commoninit[each.key].id

  # IMPORTANT
  # Ubuntu can hang is a isa-serial is not present at boot time.
  # If you find your CPU 100% and never is available this is why
  console {
    type        = "pty"
    target_port = "0"
    target_type = "serial"
  }

  graphics {
    type = "spice"
    listen_type = "address"
    autoport = "true"
  }

  lifecycle {
    ignore_changes = [cpu]
  }
}
