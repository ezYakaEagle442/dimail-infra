provider "libvirt" {
  # Configuration du fournisseur libvirt
  uri = "qemu:///system"
}

locals {
  ansible_hosts = templatefile(
    "${path.module}/ansible_hosts.tpl",
    {
      domains = [ for name, host in var.hosts: name ]
      addresses = { 
        for name, host in var.hosts:
          name => "${var.network_prefix}.${host.address}"
      }
      hosts_for_role = local.hosts_for_role
      network_prefix = var.network_prefix
    }
  )
}

resource "local_file" "ansible_hosts" {
  content  = local.ansible_hosts
  filename = "${path.module}/ansible/hosts"
}
