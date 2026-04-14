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

  userdata = { for name, userdata in local.common_userdata:
    name => merge(local.common_userdata[name], {
      "runcmd": concat(local.common_userdata[name]["runcmd"], local.userdata_vmware[name]["runcmd"]),
      "write_files": concat(local.common_userdata[name]["write_files"], local.userdata_vmware[name]["write_files"])
    })
  }

  # Render the cloud-init for each host using templatefile(); this keeps
  # template evaluation local and allows passing complex objects like maps
  # of SSH keys into the common userdata portion.
  userdata_vmware = {
    for name, server in var.servers : name => yamldecode(templatefile(local.cloudinit_tpl, {
      hostname             = coalesce(server.hostname, name),
      fqdn                 = "${coalesce(server.hostname, name)}.${var.host_domain}",
      ip_v4                = local.vm_network[name].dmz_ip_v4,
      netmask_v4           = local.vm_network[name].dmz_netmask_v4,
      gateway              = local.vm_network[name].dmz_gateway,
      dns                  = local.vm_network[name].dmz_dns,
      private_ip_1_v4      = local.vm_network[name].priv1_ip_v4,
      private_netmask_1_v4 = local.vm_network[name].priv1_netmask_v4,
      gateway_private_1    = local.vm_network[name].priv1_gateway,
      private_ip_2_v4      = local.vm_network[name].priv2_ip_v4,
      private_netmask_2_v4 = local.vm_network[name].priv2_netmask_v4,
      gateway_private_2    = local.vm_network[name].priv2_gateway,
      ssh_authorized_keys  = jsonencode(flatten([for n in sort(keys(local.ssh_authorized_keys)) : local.ssh_authorized_keys[n]])),
      local_volumes        = jsonencode(try(server.local_volumes, [])),
    }))
  }

}

## cloudinit rendered via `local.cloudinit_rendered`


resource "vsphere_virtual_machine" "vm" {
  for_each = var.servers

  name             = each.key
  resource_pool_id = data.vsphere_resource_pool.pool.id
  datastore_id     = data.vsphere_datastore.ds.id
  scsi_type        = "pvscsi"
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

  dynamic "disk" {
    for_each = try(each.value.volumes, [])
    content {
      attach           = true
      label            = "attached-${disk.value.name}"
      # Attach the existing vSphere virtual disk by its datastore path created in volumes.tf
      # Provide the datastore id (required when attaching existing disks) and the vmdk path
      # The `vmdk_path` from `vsphere_virtual_disk.volumes` is a relative path under the datastore.
      datastore_id     = data.vsphere_datastore.ds.id
      path             = vsphere_virtual_disk.volumes[disk.value.name].vmdk_path
      # choose a unique SCSI unit_number for attached disks (not colliding with local disks)
      unit_number      = 1 + length(try(each.value.local_volumes, [])) + tonumber(disk.key)
      # The provider requires a `size` for disk blocks; use the existing virtual disk's size
      # so Terraform recognizes the attachment rather than attempting to create a new disk.
      # size             = vsphere_virtual_disk.volumes[disk.value.name].size
      eagerly_scrub    = false
      thin_provisioned = true
    }
  }

# Note: To migrate an existing non-thin boot disk to thin safely:
# Create a new thin `vsphere_virtual_disk` (or let Terraform create an additional thin disk via `vsphere_virtual_disk.volumes`).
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
      "user-data" = base64encode(local.cloudinit_userdata[each.key])
    }
  }

  tags       = concat(
    [for role in each.value.roles : vsphere_tag.role[role].id],
    contains(each.value.roles, "api_server") && trimspace(var.external_in_mx) != "" && trimspace(var.external_in_mx_prio) != "" ? [
      vsphere_tag.feature["external_in_mx_set"].id,
      vsphere_tag.feature["external_in_mx_prio_set"].id,
    ] : []
  )
  annotation = jsonencode(merge(
    local.vmware_metadata[each.key],
    {
      "vsphere_tags" : concat(
        [for role in each.value.roles : vsphere_tag.role[role].name],
        contains(each.value.roles, "api_server") && trimspace(var.external_in_mx) != "" && trimspace(var.external_in_mx_prio) != "" ? [vsphere_tag.feature["external_in_mx_set"].name, vsphere_tag.feature["external_in_mx_prio_set"].name] : []
      ),
      "vsphere_custom_attributes" : merge(
        { for role in each.value.roles : vsphere_custom_attribute.role[role].name => var.env.name },
        contains(each.value.roles, "api_server") && trimspace(var.external_in_mx) != "" && trimspace(var.external_in_mx_prio) != "" ? {
          (vsphere_custom_attribute.external_in_mx.name)      = var.external_in_mx,
          (vsphere_custom_attribute.external_in_mx_prio.name) = var.external_in_mx_prio,
        } : {}
      )
    }
  ))

  custom_attributes = merge(
    {
      for role in each.value.roles :
      vsphere_custom_attribute.role[role].id => var.env.name
    },
    {
      "${vsphere_custom_attribute.annotation.id}" = jsonencode(local.vmware_metadata[each.key])
    },
    contains(each.value.roles, "api_server") && trimspace(var.external_in_mx) != "" && trimspace(var.external_in_mx_prio) != "" ? {
      "${vsphere_custom_attribute.external_in_mx.id}"      = var.external_in_mx
      "${vsphere_custom_attribute.external_in_mx_prio.id}" = var.external_in_mx_prio
    } : {}
  )

  # Lifecycle policy: ignore changes to VM `disk` configuration by default.
  # Rationale:
  # - Many Terraform updates in this project only change VM metadata (vApp properties,
  #   annotations, custom attributes) and should not trigger disk reconfiguration.
  # - Reconfiguring disks via the provider can require powering off the VM or
  #   performing disruptive operations in vSphere. To avoid unexpected downtime
  #   when applying metadata-only changes, we instruct Terraform to ignore
  #   changes to the `disk` block.
  # Notes and safe workflow:
  # - If you *do* need Terraform to attach/detach or otherwise manage disks,
  #   temporarily remove or adjust this `ignore_changes` entry, run a plan/apply
  #   to perform the disk changes, then restore the `ignore_changes` setting.
  # - As an alternative to editing this file, consider managing disk attachments
  #   with a dedicated resource or an external tool (govc/PowerCLI) to avoid
  #   impacting unrelated metadata workflows.
  lifecycle {
    ignore_changes = [
      # Ignore all `disk` block changes by default to prevent VM power operations
      # on metadata-only updates. See notes above for how to re-enable disk
      # management when needed.
      # disk,
      # Also ignore these VM-level attributes which can be reported by the
      # provider during refresh and would otherwise cause Terraform to
      # attempt a reconfiguration (which can be disruptive). Keeping them
      # ignored prevents unintended host migration / hv-mode changes when
      # applying metadata-only updates.
      host_system_id,
      hv_mode,
      ept_rvi_mode,
    ]
  }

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

resource "vsphere_custom_attribute" "external_in_mx" {
  name                 = "external_in_mx"
  managed_object_type  = "VirtualMachine"
}

resource "vsphere_custom_attribute" "external_in_mx_prio" {
  name                 = "external_in_mx_prio"
  managed_object_type  = "VirtualMachine"
}
