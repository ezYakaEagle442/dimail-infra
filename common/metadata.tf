locals {
  metadata = {for name, server in var.servers :
    name => merge({
      "Name" : name,
      "env": var.env.name,
      "env_type": var.env.type,
      "priv_fqdn" : "${name}.priv.${var.host_domain}",
      "tech_fqdn" : "${name}.${var.host_domain}",
      "Is_public" : var.networks[server.network].is_public,
      "roles": server.roles,
      },
      server.sql_server_id != null ? {
        "sql_server_id" : server.sql_server_id,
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
      contains(server.roles, "kube") ? {
        "kube_app_names": local.apps_for_kube[name],
      } : {},
      contains(server.roles, "kube") ? {
        "kube_apps": local.kube_apps_for_kube[name],
      } : {},
      contains(server.roles, "kube_worker") ? {
        "control_plane" : server.control_plane,
      } : {},
      contains(server.roles, "kubectl") ? {
        "kubes" : server.kubes
      } : {},
      contains(server.roles, "object_store") ? {
        "object_store_flavor": server.object_store_flavor,
      } : {},
      can(server.metadata) ? server.metadata : {}, 
      contains(server.roles, "idp") ? {
        "idp_flavor": server.idp_flavor,
      } : {},
    )
  }
}
