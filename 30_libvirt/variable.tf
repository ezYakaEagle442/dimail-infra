variable "network_prefix" {
  type = string
  default = "192.168.100"
}

variable "hosts" {
  type = any
  default = {
    "main" = {
       "cpu" = 2,
       "ram" = 6144,
       "address" = 10,
       "roles" = ["api_server", "cert_manager", "sql_master", "smtp", "mx", "imap_front", "imap_store", "webfront", "kube", "mail_filter", "ox", "cert_manager", "solr"],
    },
    "monitor" = {
       "cpu" = 1,
       "ram" = 1024,
       "address" = 20,
       "roles" = ["cert_user", "monitor", "kubectl"],
    },
    "backup" = {
       "cpu" = 1,
       "ram" = 3072,
       "address" = 30
       "roles" = ["backup_sql", "backup_mail", "kube_worker"],
    }
  }
}
