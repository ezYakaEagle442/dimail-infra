locals {
  metadata = {for name, server in var.servers :
    name => merge({
      "Name" : name,
      "priv_fqdn" : "${name}.priv.${var.host_domain}",
      "tech_fqdn" : "${name}.${var.host_domain}",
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
        "${name}_kube" = app.kube }] : []
      ])...) : {}
    )
  }
}
