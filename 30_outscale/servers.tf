
locals {
# As described in common/servers.tf :
  # Those locals are to be computed in the provider-specific part.

  # For each server having a public_ip:
  # server_public_ip[<server_name>] = "1.2.3.4"
  # server_public_ip[<server_name>] = "" if not a public_ip server
  server_public_ip = {
    for server_name, server in var.servers :
      server_name => outscale_vm.hosts[server_name].public_ip
  }

  # For each server having a private ip (that is, all servers):
  # server_private_ip[<server_name>] = "1.2.3.4"
  server_private_ip = {
    for server_name, server in var.servers :
      server_name => outscale_vm.hosts[server_name].private_ip
  }

  # plug userdata exactly how they commonly are
  userdata = local.common_userdata
}

locals {
  os_metadata = { for name, server in var.servers:
    name => merge(local.metadata[name], {
      "block_dev": [ for volume in server.volumes: {
        "device": volume.device,
        "mount": volume.mount,
        } ]
      },
      var.networks[server.network].is_public ? {
        "osc.fcu.eip.auto-attach" : outscale_public_ip.public_ips[name].public_ip,
        "public_ip" : outscale_public_ip.public_ips[name].public_ip,
        "Is_public" : "yes",
        } : {
        "Is_public" : "no",
        "public_ip" : outscale_public_ip.nat_ip.public_ip,
      },
    )
  }

  os_tags = { for name, data in local.os_metadata:
    name => merge(flatten([ for key, value in data:
      key == "kube_apps" ? flatten([
        # [ { "kube_app_names": join(",",keys(value)) } ],
        [ for app_name, app in value:
          [ for k_key, k_val in app:
            { "${app_name}_${k_key}": can(join(",",k_val)) ? join(",",k_val) : join("", [k_val]) }
          ]
        ]
      ]) : key == "block_dev" ? tolist([
        for item in value:
          { "Mount[${item.device}]": item.mount }
      ]) : tolist([
        { "${key}": can(join(",", value)) ? join(",", value) : join("", [value]) }
      ])
    ])...)
  }

  servers = [for name, server in var.servers :
    {
      name                     = name
      image_id                 = var.image_ids[server.image]
      vm_type                  = can(local.vm_sizes[server.size]) ? local.vm_sizes[server.size] : server.size
      subnet_id                = outscale_subnet.subnet[server.network].id
      placement_subregion_name = var.regions[var.networks[server.network].region]
      security_group_ids       = [outscale_security_group.sg_server[name].security_group_id]
      local_volumes            = server.local_volumes
      user_data                = base64encode(local.cloudinit_userdata[name])
  }]
}

resource "outscale_vm" "hosts" {
  for_each                 = { for server in local.servers : server.name => server }
  image_id                 = each.value.image_id
  vm_type                  = each.value.vm_type
  subnet_id                = each.value.subnet_id
  placement_subregion_name = each.value.placement_subregion_name
  security_group_ids       = each.value.security_group_ids
  user_data                = each.value.user_data

  dynamic "block_device_mappings" {
    for_each = each.value.local_volumes
    content {
      device_name = block_device_mappings.value.device_name
      bsu {
        volume_size = block_device_mappings.value.size
        volume_type = block_device_mappings.value.type
      }
    }
  }

  dynamic "tags" {
    for_each = local.os_tags[each.key]
    content {
      key   = tags.key
      value = tags.value
    }
  }

  lifecycle {
    ignore_changes = [
      user_data,
      image_id,
      # key_pair,
      # network,
    ]
    replace_triggered_by = [ terraform_data.wireguard_users_changed[each.key] ]
  }
}

resource "terraform_data" "wireguard_users_changed" {
  for_each = { for server in local.servers : server.name => server }
  input = contains(var.servers[each.key].roles, "wireguard") ? each.value.user_data : ""
}

