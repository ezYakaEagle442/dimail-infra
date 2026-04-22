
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
  servers = [for name, server in var.servers :
    {
      name                     = name
      image_id                 = var.image_ids[server.image]
      vm_type                  = can(local.vm_sizes[server.size]) ? local.vm_sizes[server.size] : server.size
      subnet_id                = outscale_subnet.subnet[server.network].id
      placement_subregion_name = var.regions[var.networks[server.network].region]
      security_group_ids       = [outscale_security_group.sg_server[name].security_group_id]
      local_volumes            = server.local_volumes
      tags = merge(var.global_tags, {
        "Name" : name,
        "Roles" : join(",", server.roles),
        "priv_fqdn" : "${name}.priv.${var.host_domain}",
        "tech_fqdn" : "${name}.${var.host_domain}",
        },
        {
          for volume in server.volumes:
            "Mount[${volume.device}]" => volume.mount
        },
        var.networks[server.network].is_public ? {
          "osc.fcu.eip.auto-attach" : outscale_public_ip.public_ips[name].public_ip,
          "public_ip" : outscale_public_ip.public_ips[name].public_ip,
          "Is_public" : "yes",
          } : {
          "Is_public" : "no",
          "public_ip" : outscale_public_ip.nat_ip.public_ip,
        },
        server.sql_server_id != null ? {
          "sql_server_id" : server.sql_server_id,
        } : {},
        contains(server.roles, "webfront") ? {
          "kube_apps" : join(",", [for app_name, app in var.kube_apps : app_name]),
        } : {},
        contains(server.roles, "webfront") ? {
          for app_name, app in var.kube_apps :
          "${app_name}_access" => contains(local.all_kubes, app.kube) ? "internal" : "external"
        } : {},
        # on ajoute le nom de l'app
        contains(server.roles, "webfront") ? {
          for app_name, app in var.kube_apps :
          "${app_name}_app" => app.app
        } : {},
        # on ajoute l de sources_cidr des kube_apps
        contains(server.roles, "webfront") ? {
          for app_name, app in var.kube_apps :
          "${app_name}_source_cidrs" => can(join(",", app.source_cidrs)) ? join(",", app.source_cidrs) : ""
        } : {},
        # on ajoute le kube host des kube_app
        contains(server.roles, "webfront") ? {
          for app_name, app in var.kube_apps :
          "${app_name}_kube" => app.kube
        } : {},
        # on ajoute les targets
        contains(server.roles, "webfront") ? {
          for app_name, app in var.kube_apps :
          "${app_name}_targets" => join(",", app.targets)
        } : {},
        # on ajoute les services
        contains(server.roles, "webfront") ? {
          for app_name, app in var.kube_apps :
          "${app_name}_services" => join(",", app.services)
        } : {},
        contains(server.roles, "backup_sql") ? {
          "backup_sql_src" : join(",", server.backup_sql_src),
        } : {},
        contains(server.roles, "backup_mail") ? {
          "backup_mail_src" : join(",", server.backup_mail_src),
        } : {},
        contains(server.roles, "smtp") || contains(server.roles, "mx") ? {
          "smtp_sql" : server.smtp_sql,
        } : {},
        contains(server.roles, "imap_front") || contains(server.roles, "imap_store") ? {
          "imap_sql" : server.imap_sql,
        } : {},
        contains(server.roles, "api_server") ? {
          "api_sql" : server.api_sql,
        } : {},
        contains(server.roles, "ox") ? {
          "ox_sql" : server.ox_sql,
          "ox_name" : server.ox_name,
          "ox_store" : server.ox_store,
          "ox_params" : join(",", server.ox_params),
        } : {},
        contains(server.roles, "kube") ? {
          "kube_flavor" : server.kube_flavor,
        } : {},
        contains(server.roles, "kube_worker") ? {
          "control_plane" : server.control_plane,
        } : {},
        contains(server.roles, "kubectl") ? {
          "kubes" : join(",", server.kubes)
          "kube_app_names" : join(",", flatten([for name, app in var.kube_apps :
            contains(server.kubes, app.kube) ? [name] : []
          ]))
        } : {},
        contains(server.roles, "kubectl") ? merge(flatten([
          for name, app in var.kube_apps :
          contains(server.kubes, app.kube) ?
          [{ "${name}_app" = app.app
             "${name}_kube" = app.kube
             "${name}_params" = app.params }] : []
        ])...) : {}
      )
      user_data : base64encode(local.cloudinit_userdata[name])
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
    for_each = each.value.tags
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

