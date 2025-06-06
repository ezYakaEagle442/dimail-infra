locals {
  hosts = {
    "main" = {
       "cpu" = 1,
       "ram" = 6144,
       "address" = 10,
       "roles" = ["api_server", "cert_manager", "sql_master", "smtp", "mx", "imap_front", "imap_store", "webfront", "kube", "mail_filter", "ox", "cert_manager", "solr"],
    },
    "monitor" = {
       "cpu" = 1,
       "ram" = 2048,
       "address" = 20,
       "roles" = ["cert_user", "monitor", "kubectl"],
    },
    "backup" = {
       "cpu" = 1,
       "ram" = 4096,
       "address" = 30
       "roles" = ["backup_sql", "backup_mail", "kube_worker"],
    }
  }

  all_roles = toset(flatten([ for host in local.hosts: host.roles ]))
  
  hosts_for_role = {
    for role in local.all_roles:
      role => flatten([
        for name, host in local.hosts:
          contains(host.roles, role) ? [name] : []
      ])
  }
}
