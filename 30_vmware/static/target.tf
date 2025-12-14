locals {
  cloudinit_tpl = var.os_type == "debian" ? "${path.module}/cloudinit_debian_networkd.tpl" : "${path.module}/cloudinit_ubuntu_netplan.tpl"
}

data "template_file" "cloudinit" {
  for_each = var.vms

  template = file(local.cloudinit_tpl)
  vars = {
    hostname             = each.value.hostname
    ip                   = each.value.ip
    ip_v4                = each.value.ip_v4
    netmask_v4           = each.value.netmask_v4
    gateway              = each.value.gateway
    dns                  = each.value.dns
    private_ip_1         = each.value.private_ip_1
    private_ip_1_v4      = each.value.private_ip_1_v4
    private_netmask_1_v4 = each.value.private_netmask_1_v4
    gateway_private_1    = each.value.gateway_private_1
    private_ip_2         = each.value.private_ip_2
    private_ip_2_v4      = each.value.private_ip_2_v4
    private_netmask_2_v4 = each.value.private_netmask_2_v4
    gateway_private_2    = each.value.gateway_private_2
  }
}

# https://registry.terraform.io/providers/hashicorp/vsphere/latest/docs/resources/virtual_machine#general-options
resource "vsphere_virtual_machine" "allvms" {
  for_each = var.vms

  name             = "${each.value.hostname}.centralesupelec.fr"
  resource_pool_id = data.vsphere_resource_pool.resource_pool.id
  datastore_id     = data.vsphere_datastore.datastore.id
  host_system_id   = data.vsphere_host.host.id
  folder = var.folder

  num_cpus = var.num_cpus
  memory   = var.memory

  # Primary network interface (existing DMZ network)
  network_interface {
    network_id = data.vsphere_network.network.id
  }

  # Second network interface (closed network)
  network_interface {
    network_id = data.vsphere_network.closed_network.id
  }

  # Third network interface (closed network)
  network_interface {
    network_id = data.vsphere_network.closed_network.id
  }

  wait_for_guest_net_timeout = 0
  wait_for_guest_ip_timeout  = 0

  disk {
    label            = "disk0"
    ## XXX Ne semble pas fonctionner,
    ## les .ova cloudimg Ubuntu sont en thick prov
    #thin_provisioned = true
    thin_provisioned = false
    size             = var.disk_size
  }

  cdrom {
    client_device = true
  }

  guest_id = data.vsphere_virtual_machine.ubuntu.guest_id

  clone {
    template_uuid = data.vsphere_virtual_machine.ubuntu.id

    ## XXX Try to skip 1st-boot DHCP request
    #customize {
    #  linux_options {
    #    host_name = each.value.hostname
    #    domain    = "centralesupelec.fr"
    #  }
    #  network_interface {
    #    ipv4_address = element(split("/", each.value.ip), 0)
    #    ipv4_netmask = 24
    #  }
    #  ipv4_gateway = each.value.gateway
    #}
  }

  vapp {
    properties = {
      user-data = base64encode(data.template_file.cloudinit[each.key].rendered)
      #XXX Does not work yet with Ubuntu cloudimgs, see: https://bugs.launchpad.net/cloud-images/+bug/2018225
      #network-config = base64encode(file("${path.module}/network.yml"))
    }
  }
}
