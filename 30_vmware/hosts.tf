locals {
  vm_size = {
    tiny   = { cpu = 1, memory = 512 }
    small  = { cpu = 1, memory = 1024 }
    normal = { cpu = 2, memory = 2048 }
    big    = { cpu = 2, memory = 4096 }
    huge   = { cpu = 2, memory = 8192 }
  }

  # Per-VM network selection.
  # `server.network` already drives is_public / region in dns.tf and
  # security_groups.tf — treat it as the frontend NIC selector.
  # `server.backend_network` is new and falls back to "backend" for
  # un-migrated tfvars.
  vm_fe_key = { for n, s in var.servers : n => coalesce(try(s.network, null), "frontend") }
  vm_be_key = { for n, s in var.servers : n => coalesce(try(s.backend_network, null), "backend") }

  vm_fe = { for n, _ in var.servers : n => try(var.networks[local.vm_fe_key[n]], {}) }
  vm_be = { for n, _ in var.servers : n => try(var.networks[local.vm_be_key[n]], {}) }

  # Naming note:
  # - `frontend` (var.networks key) = "DMZ publique" / external-facing DMZ (e.g. 129.175.173.0/24).
  # - `backend`  (var.networks key) = "DMZ interne"  / internal DMZ (e.g. 172.22.69.0/24).
  # The local fields keep the historic `priv*` prefix for backward compatibility,
  # but the "internal" network is itself a filtered DMZ with its own gateway —
  # not an isolated private LAN. Treat `priv1_*` as "internal-DMZ NIC".
  vm_network = {
    for name, server in var.servers : name => {
      # Public DMZ (frontend) — only use explicit `public_ip` for DMZ. If absent
      # pass an empty string so templates can choose DHCP or skip static config.
      dmz_ip_v4      = try(server.public_ip, "")
      dmz_ip_range   = try(local.vm_fe[name].ip_range, "")
      dmz_netmask_v4 = (try(local.vm_fe[name].ip_range, "") != "" ? cidrnetmask(local.vm_fe[name].ip_range) : "")
      dmz_gateway    = (try(local.vm_fe[name].ip_range, "") != "" ? cidrhost(local.vm_fe[name].ip_range, 1) : "")
      dmz_dns        = var.dmz_dns_servers

      # Internal DMZ (backend) — prefer explicit `private_ip`, else compute from
      # `private_ip_num`. The internal DMZ has its own gateway and packet
      # filtering; both NICs need a gateway so the guest can reach the
      # respective subnet's filter rules.
      priv1_ip_v4 = (
        try(server.private_ip, "") != "" ? server.private_ip :
        (try(server.private_ip_num, null) != null && try(local.vm_be[name].ip_range, "") != "" ?
        cidrhost(local.vm_be[name].ip_range, server.private_ip_num) : "")
      )
      priv1_netmask_v4 = try(local.vm_be[name].netmask, (try(local.vm_be[name].ip_range, "") != "" ? cidrnetmask(local.vm_be[name].ip_range) : ""))
      priv1_gateway    = (try(local.vm_be[name].ip_range, "") != "" ? cidrhost(local.vm_be[name].ip_range, 1) : "")

      # Private network 2 (cluster) was previously wired here as ens256 and removed
      # when the cluster network stopped being used. If you re-introduce a third NIC,
      # re-add `priv2_*` here AND a third `network_interface` block below.
    }
  }

  cloudinit_tpl = var.os_type == "debian" ? "${path.module}/cloudinit_debian_networkd.tpl" : "${path.module}/cloudinit_ubuntu_netplan.tpl"

  userdata = { for name, userdata in local.common_userdata :
    name => merge(local.common_userdata[name], {
      "runcmd" : concat(local.common_userdata[name]["runcmd"], local.userdata_vmware[name]["runcmd"]),
      "write_files" : concat(local.common_userdata[name]["write_files"], local.userdata_vmware[name]["write_files"])
    })
  }

  # Render the cloud-init for each host using templatefile(); this keeps
  # template evaluation local and allows passing complex objects like maps
  # of SSH keys into the common userdata portion.
  userdata_vmware = {
    for name, server in var.servers : name => yamldecode(templatefile(local.cloudinit_tpl, {
      hostname             = coalesce(server.hostname, name),
      fqdn                 = "${coalesce(server.hostname, name)}.${var.host_domain}",
      host_domain          = var.host_domain,
      ip_v4                = (local.vm_network[name].dmz_ip_v4 == null ? "" : tostring(local.vm_network[name].dmz_ip_v4)),
      netmask_v4           = (local.vm_network[name].dmz_netmask_v4 == null ? "" : tostring(local.vm_network[name].dmz_netmask_v4)),
      gateway              = (local.vm_network[name].dmz_gateway == null ? "" : tostring(local.vm_network[name].dmz_gateway)),
      dns                  = (local.vm_network[name].dmz_dns == null ? "" : tostring(local.vm_network[name].dmz_dns)),
      dns_list             = jsonencode([for s in split(",", (local.vm_network[name].dmz_dns == null ? "" : tostring(local.vm_network[name].dmz_dns))) : trimspace(s)]),
      private_ip_1_v4      = (local.vm_network[name].priv1_ip_v4 == null ? "" : tostring(local.vm_network[name].priv1_ip_v4)),
      private_netmask_1_v4 = (local.vm_network[name].priv1_netmask_v4 == null ? "" : tostring(local.vm_network[name].priv1_netmask_v4)),
      gateway_private_1    = (local.vm_network[name].priv1_gateway == null ? "" : tostring(local.vm_network[name].priv1_gateway)),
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
  # guest_id must match the template's guest_id in vSphere; the Debian-12
  # template was registered with the legacy "debian10_64Guest" identifier and
  # `vsphere_virtual_machine` clone refuses any other value. Do not "fix" this
  # to debian12_64Guest unless the template is re-imported with that id first.
  guest_id       = var.os_type == "debian" ? "debian10_64Guest" : "ubuntu64Guest"
  folder         = var.folder
  host_system_id = data.vsphere_host.host.id

  disk {
    label = "disk0"
    # Boot disk size is configurable per-server via `disk_size` in var.servers.
    # The schema lives in common/variables.tf; if that field is absent the try()
    # falls back to 20GB so the module still applies. To make `disk_size`
    # first-class, add `optional(number)` to the servers schema in common.
    size          = try(each.value.disk_size, 20)
    unit_number   = 0
    eagerly_scrub = false
    # keep existing provisioning for the boot disk to avoid immutable changes
    thin_provisioned = false
  }

  dynamic "disk" {
    for_each = try(each.value.volumes, [])
    content {
      attach = true
      label  = "attached-${disk.value.name}"
      # Attach the existing vSphere virtual disk by its datastore path created in volumes.tf.
      # Provide the datastore id (required when attaching existing disks) and the vmdk path.
      # The `vmdk_path` from `vsphere_virtual_disk.volumes` is a relative path under the datastore.
      datastore_id = data.vsphere_datastore.ds.id
      path         = vsphere_virtual_disk.volumes[disk.value.name].vmdk_path
      # choose a unique SCSI unit_number for attached disks (not colliding with local disks).
      # Same arithmetic also computed in volumes.tf output and metadata.tf block_dev — keep in sync.
      unit_number = 1 + length(try(each.value.local_volumes, [])) + tonumber(disk.key)
      # The provider requires a `size` for disk blocks; use the existing virtual disk's size
      # so Terraform recognizes the attachment rather than attempting to create a new disk.
      # size             = vsphere_virtual_disk.volumes[disk.value.name].size
      eagerly_scrub    = false
      thin_provisioned = true
    }
  }

  # Note: To migrate an existing non-thin boot disk to thin safely:
  # 1. Create a new thin `vsphere_virtual_disk` (or let Terraform create one via `vsphere_virtual_disk.volumes`).
  # 2. Attach it to the VM at a new `unit_number` (e.g. 100) and boot the VM.
  # 3. Copy data from the old disk to the new disk inside the guest (rsync/dd).
  # 4. Update configs to use the new disk, detach the old disk, then optionally remove it.
  # This avoids trying to change `thin_provisioned` in-place which the provider disallows.

  # DMZ interface (frontend NIC #1 — ens192)
  network_interface {
    network_id   = data.vsphere_network.networks[local.vm_fe_key[each.key]].id
    adapter_type = "vmxnet3"
  }

  # Private network 1 (backend NIC #2 — ens224)
  network_interface {
    network_id   = data.vsphere_network.networks[local.vm_be_key[each.key]].id
    adapter_type = "vmxnet3"
  }

  # Private network 2 (cluster) removed — cluster network not used. See vm_network local above.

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

  # All Terraform-injected metadata travels via a single vSphere custom
  # attribute (`dimail_metadata`). Notes/annotation and per-role tags are
  # intentionally NOT set — the inventory script reads only the custom
  # attribute. See documentation/inventory-custom-attributes-only.md.
  custom_attributes = {
    "${vsphere_custom_attribute.dimail_metadata.id}" = jsonencode(local.vmware_metadata[each.key])
  }

  # Lifecycle policy for VM-level attributes:
  # - host_system_id, hv_mode, ept_rvi_mode are read by the provider during refresh
  #   and would otherwise force reconfiguration on metadata-only updates. They are
  #   ignored to avoid unintended host migration / hv-mode flips when applying
  #   vApp / annotation / custom-attribute changes.
  # - Disk changes are NOT ignored. If you need to skip disk reconfiguration
  #   during a metadata-only apply (e.g. to avoid powering off the VM), add
  #   `disk,` to ignore_changes temporarily, run the apply, then restore.
  # - As an alternative, manage disk attachments out-of-band with govc/PowerCLI
  #   to keep this Terraform module focused on metadata workflows.
  lifecycle {
    ignore_changes = [
      host_system_id,
      hv_mode,
      ept_rvi_mode,
    ]
  }

  depends_on = [
    vsphere_custom_attribute.dimail_metadata,
  ]
}

resource "vsphere_custom_attribute" "dimail_metadata" {
  name                = "dimail_metadata"
  managed_object_type = "VirtualMachine"
}
