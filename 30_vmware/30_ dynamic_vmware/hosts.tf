locals {
  vm_size = {
    small  = { cpu = 1, memory = 1024 }
    normal = { cpu = 2, memory = 2048 }
    big    = { cpu = 3, memory = 4096 }
    huge   = { cpu = 4, memory = 8192 }
  }

  # Compute IPs and netmasks for each VM and each interface
  vm_network = {
    for name, vm in var.vms : name => {
      # DMZ (frontend)
      dmz_ip_v4      = cidrhost(var.networks["frontend"].ip_range, vm.private_ip_num)
      dmz_netmask_v4 = cidrnetmask(var.networks["frontend"].ip_range)
      dmz_gateway    = cidrhost(var.networks["frontend"].ip_range, 1)
      dmz_dns        = "138.195.194.23,138.195.194.24"

      # Private network 1 (backend)
      priv1_ip_v4      = cidrhost(var.networks["backend"].ip_range, vm.private_ip_num)
      priv1_netmask_v4 = cidrnetmask(var.networks["backend"].ip_range)
      priv1_gateway    = cidrhost(var.networks["backend"].ip_range, 1)

      # Private network 2 (cluster)
      priv2_ip_v4      = cidrhost(var.networks["cluster"].ip_range, vm.private_ip_num)
      priv2_netmask_v4 = cidrnetmask(var.networks["cluster"].ip_range)
      priv2_gateway    = cidrhost(var.networks["cluster"].ip_range, 1)
    }
  }

  cloudinit_tpl = var.os_type == "debian" ? "${path.module}/cloudinit_debian_networkd.tpl" : "${path.module}/cloudinit_ubuntu_netplan.tpl"

  ssh_keys = join("\n", [for k in values(var.ssh_public_keys) : "      - ${k}"])
}

data "template_file" "cloudinit" {
  for_each = var.vms
  template = file(local.cloudinit_tpl)
  vars = {
    hostname             = each.value.hostname
    fqdn                 = "${each.value.hostname}.${var.host_domain}"
    # DMZ
    ip_v4                = local.vm_network[each.key].dmz_ip_v4
    netmask_v4           = local.vm_network[each.key].dmz_netmask_v4
    gateway              = local.vm_network[each.key].dmz_gateway
    dns                  = local.vm_network[each.key].dmz_dns
    # Private 1
    private_ip_1_v4      = local.vm_network[each.key].priv1_ip_v4
    private_netmask_1_v4 = local.vm_network[each.key].priv1_netmask_v4
    gateway_private_1    = local.vm_network[each.key].priv1_gateway
    # Private 2
    private_ip_2_v4      = local.vm_network[each.key].priv2_ip_v4
    private_netmask_2_v4 = local.vm_network[each.key].priv2_netmask_v4
    gateway_private_2    = local.vm_network[each.key].priv2_gateway
    ssh_keys             = local.ssh_keys
    admin_user           = var.admin_user
    admin_pass           = var.admin_pass
    ansible_pass         = var.ansible_pass
  }
}

resource "vsphere_virtual_machine" "vm" {
  for_each = var.vms

  name             = each.key
  resource_pool_id = data.vsphere_resource_pool.pool.id
  datastore_id     = data.vsphere_datastore.ds.id
  num_cpus         = local.vm_size[each.value.size].cpu
  memory           = local.vm_size[each.value.size].memory
  guest_id         = var.os_type == "debian" ? "debian10_64Guest" : "ubuntu64Guest"
  folder           = var.folder
  host_system_id   = data.vsphere_host.host.id

  disk {
    label            = "disk0"
    size             = each.value.disk_size
    eagerly_scrub    = false
    thin_provisioned = true
  }

  # DMZ interface
  network_interface {
    network_id   = data.vsphere_network.networks["frontend"].id
    adapter_type = "vmxnet3"
  }

  # Private network 1
  network_interface {
    network_id   = data.vsphere_network.networks["backend"].id
    adapter_type = "vmxnet3"
  }

  # Private network 2
  network_interface {
    network_id   = data.vsphere_network.networks["cluster"].id
    adapter_type = "vmxnet3"
  }

  cdrom {
    client_device = true
  }

  clone {
    template_uuid = data.vsphere_virtual_machine.template.id
  }

  vapp {
    properties = {
      "user-data" = base64encode(data.template_file.cloudinit[each.key].rendered)
    }
  }

  tags = concat(
    [for role in each.value.roles : vsphere_tag.role[role].id],
    [vsphere_tag.env.id, vsphere_tag.role["vmware"].id]
  )
  annotation = local.metadata[each.key]
}