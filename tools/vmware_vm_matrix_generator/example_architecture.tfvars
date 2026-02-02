# Example minimal architecture.tfvars for the generator

networks = {
  frontend = { ip_range = "138.195.193.128/26" }
  backend  = { ip_range = "10.0.0.0/24" }
  cluster  = { ip_range = "172.16.0.0/24" }
}

env = {
  name = "vspheredev"
}

volumes = {
  maildir01main = { size = 10 }
  mailbackup01 = { size = 1 }
}

servers = {
  main = {
    size = "huge"
    private_ip_num = 2
    roles = ["api_server", "ox"]
    volumes = ["maildir01main", "/var/mail", "extra-data", "/var/lib/data"]
  }

  backup = {
    size = "normal"
    private_ip_num = 3
    roles = ["backup_sql", "backup_mail"]
    volumes = ["mailbackup01", "/backup/mail/store01"]
  }
}
