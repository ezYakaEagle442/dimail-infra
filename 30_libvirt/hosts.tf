locals {
  all_roles = toset(flatten([ for host in var.hosts: host.roles ]))
  
  hosts_for_role = {
    for role in local.all_roles:
      role => flatten([
        for name, host in var.hosts:
          contains(host.roles, role) ? [name] : []
      ])
  }
}

resource "libvirt_network" "dimail" {
  name = "dimail"
  domain = "example.com"
  mode = "nat"
  addresses = ["${var.network_prefix}.0/24"]
  # dhcp { 
  #   enabled = true
  # }
  dns {
    enabled = true
  }
  autostart = true
}

resource "libvirt_domain" "domain" {
  for_each = var.hosts
  name = "${each.key}"
  memory = each.value.ram
  vcpu = each.value.cpu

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
}
