provider "libvirt" {
  # Configuration du fournisseur libvirt
  uri = "qemu:///system"
}

locals {
  ansible_hosts = templatefile(
    "${path.module}/ansible_hosts.tpl",
    {
      domains = [ for name, server in var.servers: name ]
      addresses = { 
        for name, server in var.servers:
          name => cidrhost(var.network_range, server.private_ip_num)
      }
      servers_for_role = local.servers_for_role
    }
  )
}

resource "local_file" "ansible_hosts" {
  content  = local.ansible_hosts
  filename = "${path.module}/ansible/hosts"
}
