locals {
  vm_size = {
    small = {
      cpu = 1
      memory = 1024
    }
    normal = {
      cpu = 2 
      memory = 2048
    },
    big = {
      cpu = 3 
      memory = 4096 
    },
    huge = {
      cpu = 4
      memory = 8192
    },
  }

  userdata = local.common_userdata
  server_public_ip = { for name, server in var.servers : name => "${cidrhost(var.networks[server.network].ip_range, server.private_ip_num)}" }
  server_private_ip = { for name, server in var.servers : name => "${cidrhost(var.networks[server.network].ip_range, server.private_ip_num)}" }
}

resource "proxmox_virtual_environment_vm" "debian_vm" {
  for_each = var.servers
  name      = each.key
  node_name = "proxmox"

  # should be true if qemu agent is not installed / enabled on the VM
  stop_on_destroy = true

  disk {
    datastore_id = "local-lvm"
    import_from  = proxmox_virtual_environment_download_file.release_20231228_debian_12_bookworm_qcow2_img.id
    interface    = "virtio0"
    iothread     = true
    discard      = "on"
    size         = 25
  }

  cpu {
    cores        = local.vm_size[each.value.size].cpu
    type         = "x86-64-v2-AES"  # recommended for modern CPUs
  }

  memory {
    dedicated = local.vm_size[each.value.size].memory
    floating  = local.vm_size[each.value.size].memory
  }

  initialization {
    # uncomment and specify the datastore for cloud-init disk if default `local-lvm` is not available
    # datastore_id = "local-lvm"
    user_data_file_id = proxmox_virtual_environment_file.cloudinit[each.key].id
    ip_config {
      ipv4 {
        address = "${cidrhost(var.networks[each.value.network].ip_range, each.value.private_ip_num)}/24"
        gateway = cidrhost(var.networks[each.value.network].ip_range, 1)
      }
    }

    # user_data_file_id = proxmox_virtual_environment_file.cloud_config.id
  }
  
  network_device {
    bridge = "${proxmox_virtual_environment_sdn_vnet.virtual_network[each.value.network].id}"
    model = "virtio"
  }

  description = jsonencode(local.metadata[each.key])
  tags = sort(["env-${var.env.name}", "mecol"])
}

resource "proxmox_virtual_environment_file" "cloudinit" {
  for_each = var.servers
  content_type = "snippets"        # Cloud-init files are stored as snippets in Proxmox
  datastore_id = "local"           # Local datastore used to store the snippet
  node_name    = var.regions[each.value.region]     # The Proxmox node where the file will be uploaded

  source_raw {
    file_name = "${each.key}.cloud-config.yaml" # The name of the snippet file
    data      = local.cloudinit_userdata[each.key]
  }
}

