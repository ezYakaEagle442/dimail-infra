locals {
  vm_size = {
    tiny   = { cpu = 1, memory = 512 }
    small  = { cpu = 1, memory = 1024 }
    normal = { cpu = 2, memory = 2048 }
    big    = { cpu = 2, memory = 4096 }
    huge   = { cpu = 2, memory = 8192 }
  }

  # Compute IPs and netmasks for each VM and each interface
  vm_network = {
    for name, server in var.servers : name => {
      # DMZ (frontend)
      dmz_ip_v4      = cidrhost(var.networks["frontend"].ip_range, server.private_ip_num)
      dmz_netmask_v4 = cidrnetmask(var.networks["frontend"].ip_range)
      dmz_gateway    = cidrhost(var.networks["frontend"].ip_range, 1)
      dmz_dns        = "138.195.194.23,138.195.194.24"

      # Private network 1 (backend)
      priv1_ip_v4      = cidrhost(var.networks["backend"].ip_range, server.private_ip_num)
      priv1_netmask_v4 = cidrnetmask(var.networks["backend"].ip_range)
      priv1_gateway    = cidrhost(var.networks["backend"].ip_range, 1)

      # Private network 2 (cluster)
      priv2_ip_v4      = cidrhost(var.networks["cluster"].ip_range, server.private_ip_num)
      priv2_netmask_v4 = cidrnetmask(var.networks["cluster"].ip_range)
      priv2_gateway    = cidrhost(var.networks["cluster"].ip_range, 1)
    }
  }

  cloudinit_tpl = var.os_type == "debian" ? "${path.module}/cloudinit_debian_networkd.tpl" : "${path.module}/cloudinit_ubuntu_netplan.tpl"

}

data "template_file" "cloudinit" {
  for_each = var.servers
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
    ssh_authorized_keys  = jsonencode(local.ssh_authorized_keys)
    local_volumes        = jsonencode(try(each.value.local_volumes, []))
  }
}

resource "vsphere_virtual_machine" "vm" {
  for_each = var.servers

  name             = each.key
  resource_pool_id = data.vsphere_resource_pool.pool.id
  datastore_id     = data.vsphere_datastore.ds.id
  scsi_type        = "pvscsi"
  # Ensure enough SCSI controllers to hold boot + local + attached disks.
  scsi_controller_count = max(
    1,
    ceil((1 + length(try(each.value.local_volumes, [])) + length(try(each.value.volumes, []))) / 15)
  )
  num_cpus         = local.vm_size[each.value.size].cpu
  memory           = local.vm_size[each.value.size].memory
  guest_id         = var.os_type == "debian" ? "debian10_64Guest" : "ubuntu64Guest"
  folder           = var.folder
  host_system_id   = data.vsphere_host.host.id

  disk {
    label            = "disk0"
    size             = try(each.value.disk_size, 20)
    unit_number      = 0
    eagerly_scrub    = false
    # keep existing provisioning for the boot disk to avoid immutable changes
    thin_provisioned = false
  }

  # Attach independent datastore-backed VMDKs created by `vsphere_virtual_disk.volumes`.
  dynamic "disk" {
    for_each = try(each.value.volumes, [])
    content {
      label       = "attached-${disk.value.name}"
      attach      = true
      path        = vsphere_virtual_disk.volumes[disk.value.name].vmdk_path
      datastore_id = data.vsphere_datastore.ds.id
      # choose a unique SCSI unit_number for attached disks (not colliding with local disks)
      unit_number = 1 + length(try(each.value.local_volumes, [])) + tonumber(disk.key)
      eagerly_scrub    = false
      # provisioning (thin/eager) is controlled by the `vsphere_virtual_disk` resource.
    }
  }
  # Note: hot-attach behavior depends on the VM hardware version and SCSI controller
  # configuration in vSphere. The provider will attempt a hot-attach when possible;
  # if vCenter/ESXi requires the VM to be powered off for attach, the provider may
  # perform that shutdown. Ensure SCSI controllers support hot-plug and the VM's
  # hardware supports hot-add for disks to avoid shutdowns.

# Note: To migrate an existing non-thin boot disk to thin safely:
# 1. Create a new thin `vsphere_virtual_disk` (or let Terraform create an additional thin disk via `vsphere_virtual_disk.volumes`).
# 2. Attach it to the VM at a new `unit_number` (e.g. 100) and boot the VM.
# 3. Copy data from the old disk to the new disk inside the guest (rsync/dd).
# 4. Update any configs to use the new disk, detach the old disk, then optionally remove it.
# This avoids trying to change `thin_provisioned` in-place which the provider disallows.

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

  tags       = [for role in each.value.roles : vsphere_tag.role[role].id]
  annotation = jsonencode(local.vmware_metadata[each.key])

  custom_attributes = merge(
    {
      for role in each.value.roles :
      vsphere_custom_attribute.role[role].id => var.env.name
    },
    {
      "${vsphere_custom_attribute.annotation.id}" = jsonencode(local.vmware_metadata[each.key])
    }
  )

  depends_on = [
    vsphere_custom_attribute.annotation,
    vsphere_custom_attribute.role
  ]
}

resource "vsphere_custom_attribute" "role" {
  for_each             = { for role in local.roles : role => role }
  name                 = each.key
  managed_object_type  = "VirtualMachine"
}

resource "vsphere_custom_attribute" "annotation" {
  name                 = "annotation"
  managed_object_type  = "VirtualMachine"
}
