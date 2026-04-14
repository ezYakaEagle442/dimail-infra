locals {
  # Definition of a 'rule'
  # In a rule, the 'from' can be:
  # - a cidr value (1.2.3.4/5), as a string
  # - role:<role_name>
  # - kube_app:<app_name>
  # - kube:<kube_name>
  # - server:<server_name>

  # The rules applied to every server.
  rules_for_all = [
    { name = "ssh", proto = "tcp", from = "role:bastion", port = "22" },
    { name = "ssh", proto = "tcp", from = "role:monitor", port = "22" },
    { name = "ssh", proto = "tcp", from = "role:api_server", port = "22" },
    { name = "nrpe", proto = "tcp", from = "role:monitor", port = "5666" },
    { name = "ping", proto = "icmp", from = "role:monitor", port = "0" },
    { name = "node_exporter", proto = "tcp", from = "role:monitor", port = "9100" }
  ]

  # For each role, the rules to be applied.
  # NB : This variable (its keys) define the known roles !
  mandatory_rules_for_role = {
    "main" = [],
    "api_server" = [
      { name = "api", proto = "tcp", from = "role:webfront", port = "8000" },
      { name = "api", proto = "tcp", from = "role:monitor", port = "8000" },
      { name = "messagerie", proto = "tcp", from = "role:webfront", port = "8005" },
      { name = "messagerie", proto = "tcp", from = "role:monitor", port = "8005" },
    ],
    "backup_mail" = [
    ],
    "backup_sql" = [
      { name = "imap_read", proto = "tcp", from = "role:imap_front", port = "3306-3326" },
      { name = "imap_read", proto = "tcp", from = "role:imap_store", port = "3306-3326" },
      { name = "mx_read", proto = "tcp", from = "role:mx", port = "3306-3326" },
      { name = "mysql_monitor", proto = "tcp", from = "role:monitor", port = "3306-3326" },
      { name = "mysql_prom", proto = "tcp", from = "role:monitor", port = "9306-9326" },
      { name = "ox_read", proto = "tcp", from = "role:ox", port = "3306-3326" },
      { name = "smtp_read", proto = "tcp", from = "role:smtp", port = "3306-3326" },
    ],
    "bastion" = [
      length(local.servers_for_role["wireguard"]) == 0 ? 
      { name = "ssh", proto = "tcp", from = "0.0.0.0/0", port = "22" } : 
      { name = "ssh_from_wg", proto = "tcp", from = "role:wireguard", port = "22" },
      # { name = "ssh", proto = "tcp", from = "0.0.0.0/0", port = "22" }
    ],
    "cert_manager" = [
      # Rsync pour copier les certificats, http(s) pour letsenscrypt
      { name = "rsync", proto = "tcp", from = "role:cert_user", port = "873" },
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "nginx_prom", proto = "tcp", from = "role:monitor", port = "9080" },
    ],
    "cert_user" = [
      # Pour les challenges letsenscrypt
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "nginx_prom", proto = "tcp", from = "role:monitor", port = "9080" },
    ],
    "object_store" = [
      { name = "s3_from_ox", proto = "tcp", from = "role:ox", port = "3900" },
      { name = "s3_from_kube", proto = "tcp", from = "role:kube", port = "3900" },
      { name = "s3_from_kube_worker", proto = "tcp", from = "role:kube_worker", port = "3900" },
    ],
    "idp" = [],
    "imap_front" = [
      { name = "imap", proto = "tcp", from = "0.0.0.0/0", port = "143" },
      { name = "imaps", proto = "tcp", from = "0.0.0.0/0", port = "993" },
      { name = "pop", proto = "tcp", from = "0.0.0.0/0", port = "110" },
      { name = "pops", proto = "tcp", from = "0.0.0.0/0", port = "995" },
      { name = "sieve", proto = "tcp", from = "0.0.0.0/0", port = "4190" },
      { name = "dovecot_prom", proto = "tcp", from = "role:monitor", port = "9900" },
      { name = "sasl", proto = "tcp", from = "role:smtp", port = "10404" },
    ],
    "imap_store" = [
      { name = "imap", proto = "tcp", from = "role:imap_front", port = "143" },
      { name = "imaps", proto = "tcp", from = "role:imap_front", port = "993" },
      { name = "pop", proto = "tcp", from = "role:imap_front", port = "110" },
      { name = "pops", proto = "tcp", from = "role:imap_front", port = "995" },
      { name = "sieve", proto = "tcp", from = "role:imap_front", port = "4190" },
      { name = "rsync", proto = "tcp", from = "role:backup_mail", port = "873" },
      { name = "rsync", proto = "tcp", from = "role:imap_store", port = "873" },
      { name = "imap", proto = "tcp", from = "role:monitor", port = "143" },
      { name = "imaps", proto = "tcp", from = "role:monitor", port = "993" },
      { name = "dovecot_prom", proto = "tcp", from = "role:monitor", port = "9900" },
      { name = "sftp_bastion", proto = "tcp", from = "role:sftp", port = "22" },
      { name = "lmtp", proto = "tcp", from = "role:imap_front", port = "25025" },
    ],
    "keycloak" = [
      { name = "keycloak", proto = "tcp", from = "role:webfront", port = "8443" },
    ],
    "ldap_server" = [
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "ldap", proto = "tcp", from = "0.0.0.0/0", port = "389" },
      { name = "ldaps", proto = "tcp", from = "0.0.0.0/0", port = "636" },
      { name = "nginx_prom", proto = "tcp", from = "role:monitor", port = "9080" },
    ],
    "mail_filter" = [
      { name = "amavis", proto = "tcp", from = "role:smtp", port = "10024" },
      { name = "rspamd", proto = "tcp", from = "role:smtp", port = "11332" },
      { name = "postfix-spam", proto = "tcp", from = "role:smtp", port = "783" },
      { name = "ox-spam", proto = "tcp", from = "role:ox", port = "783" },
    ],
    "monitor" = [
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "nginx_prom", proto = "tcp", from = "role:monitor", port = "9080" },
    ],
    "mx" = [
      { name = "smtp", proto = "tcp", from = "0.0.0.0/0", port = "25" },
      { name = "submission", proto = "tcp", from = "0.0.0.0/0", port = "465" },
      { name = "starttls", proto = "tcp", from = "0.0.0.0/0", port = "587" },
      { name = "postfix_prom", proto = "tcp", from = "role:monitor", port = "9154" },
      { name = "amavis_return", proto = "tcp", from = "role:mail_filter", port = "10025" },
    ],
    "object_store" = [],
    "ox" = [
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "ox_appsuite", proto = "tcp", from = "role:webfront", port = "8009" },
      { name = "hazelcast", proto = "tcp", from = "role:ox", port = "5705" },
      { name = "nginx_prom", proto = "tcp", from = "role:monitor", port = "9080" },
    ],
    "smtp" = [
      { name = "smtp", proto = "tcp", from = "0.0.0.0/0", port = "25" },
      { name = "submission", proto = "tcp", from = "0.0.0.0/0", port = "465" },
      { name = "starttls", proto = "tcp", from = "0.0.0.0/0", port = "587" },
      { name = "postfix_prom", proto = "tcp", from = "role:monitor", port = "9154" },
      { name = "amavis_return", proto = "tcp", from = "role:mail_filter", port = "10025" },
    ],
    "solr" = [
      { name = "solr", proto = "tcp", from = "role:imap_store", port = "8983" },
      { name = "monitoring_solr", proto = "tcp", from = "role:monitor", port = "8983" },
      { name = "solr_prom", proto = "tcp", from = "role:monitor", port = "9854" },
    ],
    "sql_master" = [
      { name = "mysql_ox", proto = "tcp", from = "role:ox", port = "3306" },
      { name = "mysql_replica", proto = "tcp", from = "role:backup_sql", port = "3306" },
      { name = "mysql_monitor", proto = "tcp", from = "role:monitor", port = "3306" },
      { name = "mysql_prom", proto = "tcp", from = "role:monitor", port = "9306" },
    ],
    "webfront" = [
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "nginx_prom", proto = "tcp", from = "role:monitor", port = "9080" },
    ],
    "kube" = [
      { name = "kube_metrics", proto = "tcp", from = "role:monitor", port = "10250" },
      { name = "kubectl", proto = "tcp", from = "role:kubectl", port = "6443" },
    ],
    "kube_worker" = [
      { name = "kube_metrics", proto = "tcp", from = "role:monitor", port = "10250" },
    ],
    "kubectl" = [],
    "sftp" = [
      { name = "ssh", proto = "tcp", from = "0.0.0.0/0", port = "22" },
    ],
    "wireguard" = [
      { name = "wireguard", proto = "udp", from = "0.0.0.0/0", port = "51820" },
      { name = "pubkey", proto = "tcp", from = "0.0.0.0/0", port = "3615" },
    ]
  }

  # Constant : for each flavor of kube, the incoming ports/proto to open internaly for the cluster
  rules_for_kube_flavor = {
    k3s = [
      { name = "api", proto = "tcp", port = "6443" },
      { name = "flannel", proto = "udp", port = "8472" },
      { name = "flannel", proto = "udp", port = "51820-51821" },
      { name = "etcd", proto = "tcp", port = "2379-2380" },
      { name = "registry", proto = "tcp", port = "5001" },
      { name = "k3s_metrics", proto = "tcp", port = "10250" },
    ]
    rke2 = [
      { name = "api", proto = "tcp", port = "6443" },
      { name = "rke2_supervisor", proto = "tcp", port = "9345" },
      { name = "rke2_metrics", proto = "tcp", port = "10250" },
      { name = "etcd", proto = "tcp", port = "2379-2381" },
      { name = "rke2_nodeport", proto = "tcp", port = "30000-32767" },
      { name = "rke2_cilium", proto = "tcp", port = "4240" },
      { name = "rke2_cilium", proto = "udp", port = "8472" },
      { name = "rke2_cilium", proto = "udp", port = "51871" },
      { name = "rke2_cilium", proto = "icmp", port = "0" },
    ]
  }
}

