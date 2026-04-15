locals {
  metadata = {for name, server in var.servers :
    name => merge({
      "Name" : name,
      "env": var.env.name,
      "priv_fqdn" : "${name}.priv.${var.host_domain}",
      "tech_fqdn" : "${name}.${var.host_domain}",
      "Is_public" : var.networks[server.network].is_public,
      "roles": server.roles,
      },
      server.sql_server_id != null ? {
        "sql_server_id" : server.sql_server_id,
      } : {},
      contains(server.roles, "webfront") ? {
        "kube_apps" : [for app_name, app in var.kube_apps : app_name],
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
        "${app_name}_source_cidrs" => can(app.source_cidrs) ? app.source_cidrs : []
      } : {},
      # on ajoute le kube host des kube_app
      contains(server.roles, "webfront") ? {
        for app_name, app in var.kube_apps :
        "${app_name}_kube" => app.kube
      } : {},
      # on ajoute les targets
      contains(server.roles, "webfront") ? {
        for app_name, app in var.kube_apps :
        "${app_name}_targets" => app.targets
      } : {},
      # on ajoute les services
      contains(server.roles, "webfront") ? {
        for app_name, app in var.kube_apps :
        "${app_name}_services" => app.services
      } : {},
      contains(server.roles, "backup_sql") ? {
        "backup_sql_src" : server.backup_sql_src,
      } : {},
      contains(server.roles, "backup_mail") ? {
        "backup_mail_src" : server.backup_mail_src,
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
      } : {},
      contains(server.roles, "ox") ? {
        "ox_params" : server.ox_params,
      } : {},
      contains(server.roles, "kube") ? {
        "kube_flavor" : server.kube_flavor,
      } : {},
      contains(server.roles, "kube_worker") ? {
        "control_plane" : server.control_plane,
      } : {},
      contains(server.roles, "kubectl") ? {
        "kubes" : server.kubes
        "kube_app_names" : flatten([for name, app in var.kube_apps :
          contains(server.kubes, app.kube) ? [name] : []
        ])
      } : {},
      contains(server.roles, "kubectl") ? merge(flatten([
        for name, app in var.kube_apps :
        contains(server.kubes, app.kube) ?
        [{
          "${name}_app" = app.app
          "${name}_kube" = app.kube
          "${name}_params" = app.params
        }] : []
      ])...) : {},
      contains(server.roles, "object_store") ? {
        "object_store_flavor": server.object_store_flavor,
      } : {},
      can(server.metadata) ? server.metadata : {} 
    )
  }
}
