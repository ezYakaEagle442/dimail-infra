provider "libvirt" {
  # Configuration du fournisseur libvirt
  uri = "qemu:///system"
}

resource "libvirt_domain" "domain" {
  for_each = local.hosts
  name = "${each.key}"
  memory = each.value.ram
  vcpu = each.value.cpu

  disk {
    volume_id = libvirt_volume.os_image[each.key].id
  }

  network_interface {
    network_name = "default"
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

locals {
  ansible_hosts = templatefile(
    "${path.module}/ansible_hosts.tpl",
    {
      domains = [ for name, host in local.hosts: name ]
      addresses = { 
        for name, host in local.hosts:
          name => "192.168.122.${host.address}"
      }
      hosts_for_role = local.hosts_for_role
    }
  )
}

resource "local_file" "ansible_hosts" {
  content  = local.ansible_hosts
  filename = "${path.module}/ansible/hosts"
}
