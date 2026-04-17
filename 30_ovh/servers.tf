# As described in common/servers.tf :

locals {
  # Those locals are to be computed in the provider-specific part.

  # For each server having a public IP address:
  # server_public_ip[<server_name>] = "1.2.3.4"
  # server_public_ip[<server_name>] = "" if not a public IP server
  server_public_ip = {
    for server_name, server in var.servers :
      server_name => var.networks[server.network].is_public ? module.public_ips[server_name].ip : ""
  }

  # For each server having a private ip (that is, all servers):
  # server_private_ip[<server_name>] = "1.2.3.4"
  server_private_ip = {
    for server_name, server in var.servers :
      server_name => cidrhost(module.private_network["backend-network"].subnet[var.regions[server.region]].cidr, server.private_ip_num)
  }

  servers = {
    for name, server in var.servers :
    name => {
      image = server.image
      size = server.size
      public_ip = local.server_public_ip[name]
      is_public = var.networks[server.network].is_public
      sql_server_id = can(server.sql_server_id) ? server.sql_server_id : ""
      api_sql = can(server.api_sql) ? server.api_sql : ""
      imap_sql = can(server.imap_sql) ? server.imap_sql : ""
      smtp_sql = can(server.smtp_sql) ? server.smtp_sql : ""
      ox_sql = can(server.ox_sql) ? server.ox_sql : ""
      backup_sql_src = can(server.backup_sql_src) ? server.backup_sql_src : []
      backup_mail_src = can(server.backup_mail_src) ? server.backup_mail_src : []
      ox_name = can(server.ox_name) ? server.ox_name : ""
      ox_store = can(server.ox_store) ? server.ox_store : ""
      ox_params = can(server.ox_params) ? server.ox_params : []
      hostname = server.hostname
      region = var.regions[server.region]
      roles = server.roles
      volumes = server.volumes
      ox8_clusters = join(",", [for name, cluster in var.ox8_clusters: name])
    }

  }

  # plug userdata exactly as they commonly are
  userdata = local.common_userdata

  ovh_metadata = {
    for name, server in var.servers:
      name => merge(
        local.metadata[name],
        {
          for volume in server.volumes:
            "mount_${openstack_blockstorage_volume_v3.volumes[volume.name].id}" => volume.mount
        },
        var.networks[server.network].is_public ? { 
          "public_ip" = local.server_public_ip[name]
        } : {},
        {
          "ovh-monthly-instance" = "${var.env.type}" == "prod" ? 1 : 0
        },
    )
  }

  ovh_metadata_serialized = { for name, data in local.ovh_metadata:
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

  old_ovh_metadata_for_server = {
    for name, server in local.servers:
      name => merge(
        {
          "hostname"             = "${server.hostname}"
          "ssh"                  = "${server.hostname}.${var.host_domain}"
          "priv_fqdn"            = "${server.hostname}.priv.${var.host_domain}"
          "ovh-monthly-instance" = "${var.env.type}" == "prod" ? 1 : 0
          "roles"                = join(",",server.roles)
          "sql_server_id"        = can(server.sql_server_id) ? server.sql_server_id : null
          "api_sql"              = can(server.api_sql) ? server.api_sql : null
          "imap_sql"             = can(server.imap_sql) ? server.imap_sql : null
          "smtp_sql"             = can(server.smtp_sql) ? server.smtp_sql : null
          "ox8_clusters"         = contains(server.roles,"webfront") ? join(",", [for name, cluster in var.ox8_clusters: name]) : ""
          "env_name"             = var.env.name
          "env_hosting"          = var.env.hosting
          "env_type"             = var.env.type
        },
        can(server.public_ip) ? { 
          "public_ip" = server.public_ip
        } : {},
        contains(server.roles, "backup_sql") ? {
          "backup_sql_src" : join(",", server.backup_sql_src),
        } : { },
        contains(server.roles, "backup_mail") ? {
          "backup_mail_src" : join(",",server.backup_mail_src)
        } : { },
        contains(server.roles, "ox") ? {
          "ox_sql" : server.ox_sql,
          "ox_name" : server.ox_name,
          "ox_store" : server.ox_store,
          "ox_params" : join(",", server.ox_params),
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
        contains(server.roles, "kube") ? {
          "kube_flavor": var.servers[name].kube_flavor,
        } : {},
        contains(server.roles, "kubectl") ? {
          "kubes": join(",", var.servers[name].kubes),
          "kube_app_names" : join(",", flatten([for ap_name, app in var.kube_apps :
            contains(var.servers[name].kubes, app.kube) ? [ap_name] : []
          ]))
        } : {},
        contains(server.roles, "kube_worker") ? {
          "control_plane": var.servers[name].control_plane,
        } : {},
        contains(server.roles, "kubectl") ? merge(flatten([
          for ap_name, app in var.kube_apps :
          contains(var.servers[name].kubes, app.kube) ?
          [{ "${ap_name}_app" = app.app
          "${ap_name}_kube" = app.kube }] : []
        ])...) : {},
        {
          for ox8_name, cluster in var.ox8_clusters:
            "${ox8_name}_access" => "external"
        }, {
          for volume in server.volumes:
            "mount_${openstack_blockstorage_volume_v3.volumes[volume.name].id}" => volume.mount
        }
      )
  }
}

resource "openstack_compute_instance_v2" "vm" {
  for_each        = local.servers
  name            = each.key
  region          = each.value.region
  image_id        = data.openstack_images_image_v2.debian["${each.value.image}-${each.value.region}"].id
  flavor_id       = data.openstack_compute_flavor_v2.size["${each.value.size}-${each.value.region}"].id

  metadata        = local.ovh_metadata_serialized[each.key]
  user_data       = local.cloudinit_userdata[each.key]

  tags = concat([for r in each.value.roles : "rle-${r}"], ["archi-mecol", "hosting-ovh", "env-${var.env.name}"])
  dynamic "network" {
    for_each = flatten([ each.value.is_public ? [ "oui" ] : [] ])
    content {
      port = openstack_networking_port_v2.frontnet[each.key].id
    }
  }

  lifecycle {
    ignore_changes = [
      user_data,
      image_id,
      key_pair,
      network,
    ]
  }

  depends_on = [
    openstack_networking_port_v2.frontnet
  ]
}
