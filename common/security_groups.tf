locals {
  # All the roles
  # eg: [ <role_name>, <role_name>... ]
  all_roles = keys(local.mandatory_rules_for_role)

  ###   # For each server, the list of its roles
  ###   # eg: <server_name> => [ <role_name>, <role_name>... ]
  ###   roles_for_server = {
  ###     for name, server in var.servers :
  ###     name => [ for role in server.roles : split(":", role)[0] ]
  ###   }

  # For each role, the servers having this role
  # eg: <role_name> => [ <server_name>, <server_name>... ]
  servers_for_role = {
    for role in local.all_roles :
    role => flatten([
      for name, server in var.servers :
      contains(server.roles, role) ? [name] : []
    ])
  }

  # For each server, the associated ip_ranges (private_ip/32 + maybe public_ip/32)
  # eg: <server_name> => [ private_ip/32, public_ip/32 ]
  ip_ranges_for_server = {
    for server_name, server in var.servers :
    server_name => flatten([
# FIXME private_ip du server
# FIXME public_ip du server
      #"${outscale_vm.hosts[server_name].private_ip}/32",
      "${local.server_private_ip[server_name]}/32",
      local.server_public_ip[server_name] != "" ? [ "${local.server_public_ip[server_name]}/32" ] : []
      #outscale_vm.hosts[server_name].public_ip != "" ? ["${outscale_vm.hosts[server_name].public_ip}/32"] : []
    ])
  }

  # For each role, the ip_ranges of all the servers having that role
  # eg: <role_name> => [ 1.2.3.4/32, ... ]
  ip_ranges_for_role = {
    for role in local.all_roles :
    role => flatten([
      for server_name, server in var.servers :
      contains(server.roles, role) ? local.ip_ranges_for_server[server_name] : []
    ])
  }

  # All the (local) kube clusters
  # eg: [ <kube_name>, <kube_name>... ]
  all_kubes = distinct(flatten([
    for name, server in var.servers :
    contains(server.roles, "kube") ? [name] : []
  ]))

  # For each kube, all the workers
  # eg: <kube_name> => [ <server_name>, <server_name>... ]
  workers_for_kube = {
    for kube_name in local.all_kubes :
    kube_name => flatten([
      for server_name, server in var.servers :
      contains(server.roles, "kube_worker") && server.control_plane == kube_name ? [server_name] : []
    ])
  }

  # For each kube, all the servers (workers + control_plane)
  # eg: <kube_name> => [ <server_name>, <server_name>... ]
  servers_for_kube = {
    for kube_name, workers in local.workers_for_kube :
    kube_name => concat([kube_name], workers)
  }

  # For each kube, the ip_ranges of the associated servers
  # eg: <kube_name> => [ 1.2.3.4/32, ... ]
  ip_ranges_for_kube = {
    for kube_name, servers in local.servers_for_kube :
    kube_name => flatten([
      for server_name in servers : local.ip_ranges_for_server[server_name]
    ])
  }

  # List of the kube_apps operating on an internal kube
  local_kube_apps = merge([
    for app_name, app in var.kube_apps :
    contains(local.all_kubes, app.kube) ? { "${app_name}" : app } : {}
  ]...)

  # For each (internal) kube, the list of the apps it runs
  # eg: <kube_name> => [ 'app_name', 'app_name', ... ]
  apps_for_kube = {
    for kube_name in local.all_kubes:
      kube_name => flatten([
        for app_name, app in var.kube_apps:
          app.kube == kube_name ? [app_name] : []
      ])
  }

  # For each kube_app, all the servers
  # eg: <app_name> => [ <server_name>, <server_name>... ]
  servers_for_kube_app = {
    for app_name, app in local.local_kube_apps :
    app_name => endswith(app.kube, ".") ? [] : local.servers_for_kube[app.kube]
  }

  # For each kube_app, all the ip_ranges
  # eg: <app_name> => [ 1.2.3.4/32, ... ]
  ip_ranges_for_kube_app = {
    for app_name, app in var.kube_apps :
    app_name => contains(local.all_kubes, app.kube) ? flatten([
      for server_name in local.servers_for_kube[app.kube] :
      local.ip_ranges_for_server[server_name]
    ]) : app.source_cidrs
  }

  # IP ranges for roles or kube_app or kube or server
  # eg:
  #  "role:<role_name>"     => [ 1.2.3.4/32, ... ]
  #  "kube_app:<app_name>"  => [ 1.2.3.4/32, ... ]
  #  "kube:<kube_name>"     => [ 1.2.3.4/32, ... ]
  #  "server:<server_name>" => [ private_ip/32, public_ip/32 ]
  all_ip_ranges = merge(
    {
      for role_name, ip_ranges in local.ip_ranges_for_role :
      "role:${role_name}" => ip_ranges
      }, {
      for app_name, ip_ranges in local.ip_ranges_for_kube_app :
      "kube_app:${app_name}" => ip_ranges
      }, {
      for kube_name, ip_ranges in local.ip_ranges_for_kube :
      "kube:${kube_name}" => ip_ranges
      }, {
      for server_name, ip_ranges in local.ip_ranges_for_server :
      "server:${server_name}" => ip_ranges
    }
  )

  # Server names for roles or kube_app or kube or server
  # NB : all_names and all_ip_ranges *must* contains the same keys !
  # eg:
  #  "role:<role_name>"     => [ <server_name>, <server_name>... ]
  #  "kube_app:<app_name>"  => [ <server_name>, <server_name>... ]
  #  "kube:<kube_name>"     => [ <server_name>, <server_name>... ]
  #  "server:<server_name>" => [ <server_name> ]
  all_names = merge(
    {
      for role_name, server_names in local.servers_for_role :
      "role:${role_name}" => server_names
      }, {
      for app_name, server_names in local.servers_for_kube_app :
      "kube_app:${app_name}" => server_names
      }, {
      for kube_name, server_names in local.servers_for_kube :
      "kube:${kube_name}" => server_names
      }, {
      for server_name, ip_ranges in local.ip_ranges_for_server :
      "server:${server_name}" => [server_name]
    }
  )

  # The rules applied to every server.
  # In a rule, the 'from' can be:
  # - a cidr value (1.2.3.4/5), as a string
  # - role:<role_name>
  # - kube_app:<app_name>
  # - kube:<kube_name>
  # - server:<server_name>
  rules_for_all = [
    { name = "ssh", proto = "tcp", from = "role:bastion", port = "22" },
    { name = "ssh", proto = "tcp", from = "role:monitor", port = "22" },
    { name = "ssh", proto = "tcp", from = "role:api_server", port = "22" },
    { name = "nrpe", proto = "tcp", from = "role:monitor", port = "5666" },
    { name = "ping", proto = "icmp", from = "role:monitor", port = "-1" },
    { name = "node_exporter", proto = "tcp", from = "role:monitor", port = "9100" }
  ]

  # For each role, the rules to be applied.
  # NB : This variable (its keys) define the known roles !
  mandatory_rules_for_role = {
    "main" = [],
    "api_server" = [
      { name = "api", proto = "tcp", from = "role:webfront", port = "8000" },
      { name = "messagerie", proto = "tcp", from = "role:webfront", port = "8005" },
      { name = "api", proto = "tcp", from = "role:monitor", port = "8000" },
#      { name = "api pour ox8", proto = "tcp", from = "role:ox8", port = "8000" },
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
#      { name = "ox8_read", proto = "tcp", from = "role:ox8", port = "3306-3326" },
      { name = "smtp_read", proto = "tcp", from = "role:smtp", port = "3306-3326" },
    ],
    "bastion" = [
      { name = "ssh", proto = "tcp", from = "0.0.0.0/0", port = 22 },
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
    "imap_front" = [
      { name = "imap", proto = "tcp", from = "0.0.0.0/0", port = "143" },
      { name = "imaps", proto = "tcp", from = "0.0.0.0/0", port = "993" },
      { name = "pop", proto = "tcp", from = "0.0.0.0/0", port = "110" },
      { name = "pops", proto = "tcp", from = "0.0.0.0/0", port = "995" },
      { name = "sieve", proto = "tcp", from = "0.0.0.0/0", port = "4190" },
      { name = "dovecot_prom", proto = "tcp", from = "role:monitor", port = "9900" },
    ],
    "imap_store" = [
      { name = "imap", proto = "tcp", from = "role:imap_front", port = "143" },
      { name = "imaps", proto = "tcp", from = "role:imap_front", port = "993" },
      { name = "pop", proto = "tcp", from = "role:imap_front", port = "110" },
      { name = "pops", proto = "tcp", from = "role:imap_front", port = "995" },
      { name = "sieve", proto = "tcp", from = "role:imap_front", port = "4190" },
      { name = "rsync", proto = "tcp", from = "role:backup_mail", port = "873" },
      { name = "dovecot_prom", proto = "tcp", from = "role:monitor", port = "9900" },
      { name = "sftp_bastion", proto = "tcp", from = "role:sftp", port = "22" },
    ],
#    "ox8" = [
#      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
#      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
#      { name = "nginx_prom", proto = "tcp", from = "role:monitor", port = "9080" },
#      { name = "http_to_kind", proto = "tcp", from = "role:webfront", port = "8888" },
#    ],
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
#      { name = "mysql_k8s", proto = "tcp", from = "role:ox8", port = "3306" },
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
      { name = "ssh", proto = "tcp", from = "0.0.0.0/0", port = 22 },
    ],
  }

  # For each role, the rules required to grant the access listed in the targets of the kube_apps
  # (uses the from = "kube_app:<app_name>" syntax)
  # eg: <role_name> => [ {name, proto, from, port}, ... ]
  kube_app_rules_for_role = {
    for role_name in local.all_roles :
    role_name => flatten([
      for app_name, app in var.kube_apps : [
        for i, target in app.targets :
        split(":", target)[0] == role_name ? [{
          name  = "kube_app_${app_name}_targets_${i}",
          proto = "tcp",
          from  = "kube_app:${app_name}",
          port  = split(":", target)[1]
        }] : []
      ]
    ])
  }

  # Now, we merge all the rules related to a role, into rules_for_role:
  # - mandatory_rules_for_role : applied to all servers having this role (staticaly defined)
  # - kube_app_rules_for_role : access granted for the kube_apps
  # - vars.extra_rules_for_role : globaly defined in the architecture description
  # eg: <role_name> => [ {name, proto, from, port}, ... ]
  rules_for_role = {
    for role in local.all_roles :
    role => concat(
      local.mandatory_rules_for_role[role],
      local.kube_app_rules_for_role[role],
      contains(keys(var.extra_rules_for_role), role) ? var.extra_rules_for_role[role] : []
    )
  }

  ###
  ### Now, we are going to compute specific rules for the servers
  ###

  # For each server, says of what kube_apps it is the control-plane
  # eg: 
  #   <server_name> => []  (not a control-plane)
  #   <server_name> => [ <app_name>... ] (it is a control-plane)
  kube_apps_for_control_plane = {
    for server_name, server in var.servers :
    server_name => [
      for app_name, app in var.kube_apps : flatten([
        app.kube == server_name ? [app_name] : []
      ])
    ]
  }

  # For each server, says of what kube_apps it is a worker
  # eg:
  #   <server_name> => []   (not a kube worker)
  #   <server_name> => [ <app_name>... ] (it is a kube worker)
  kube_apps_for_worker = {
    for server_name, server in var.servers :
    server_name => server.control_plane != null ? local.kube_apps_for_control_plane[server.control_plane] : []
  }

  # For each server, says of what kube_apps it is either a worker or the control-plane
  # eg:
  #   <server_name> => []   (not involved in kube)
  #   <server_name> => [ <app_name>... ] (server is part of a kube cluster)
  kube_apps_for_server = {
    for server_name, server in var.servers :
    server_name => flatten(concat(
      local.kube_apps_for_worker[server_name], local.kube_apps_for_control_plane[server_name]
    ))
  }

# TODO
  # For each kube, the rules it needs
  # <kube_name> => [ "rule", "rule" ]
  # It contains:
  # - all the rules related to the services published by that kube
  # - all the rules related to the flavor of that kube
  rules_for_kube = {
    for kube_name in local.all_kubes:
      kube_name => concat(
        flatten([
        # All the rules related to all the app publishing services runned by this kube
        for app_name in local.apps_for_kube[kube_name] : [
          for i, service in var.kube_apps[app_name].services : {
            name  = "kube_${app_name}_service_${i}",
            proto = "tcp",
            from  = "role:${split(":", service)[0]}",
            port  = split(":", service)[1],
          }
        ]]), [
        # All the rules related to the flavor
        for rule in local.rules_for_kube_flavor[var.servers[kube_name].kube_flavor] :
          {
            name  = "kube_trafic_${kube_name}_${rule.name}"
            proto = rule.proto
            from  = "kube:${kube_name}"
            port  = rule.port
          }
        ]
     )
  }

  # For each server, list the rules opening access for the services provided by a kube_app
# TODO Chez OVH, un security-group "kube-<kube_name>-region", il ouvre des accès pour les services listés (ergo, publiés)
  # eg: <server_name> => [ {name, proto, from, port} ... ]
  kube_services_rules_for_server = {
    for server_name, app_names in local.kube_apps_for_server :
    server_name => flatten([
      for app_name in app_names : [
        for i, service in var.kube_apps[app_name].services : [{
          name  = "kube_${app_name}_service_${i}",
          proto = "tcp",
          from  = "role:${split(":", service)[0]}",
          port  = split(":", service)[1],
        }]
      ]
    ])
  }

  # Constant : for each flavor of kube, the incoming ports/proto to open internaly for the cluster
  rules_for_kube_flavor = {
    k3s = [
      { name = "api", proto = "tcp", port = "6443" },
      { name = "flannel", proto = "udp", port = "8472" },
      { name = "flannel", proto = "udp", port = "51820-51821" },
      { name = "etcd", proto = "tcp", port = "2379-2380" },
      { name = "registry", proto = "tcp", port = "5001" },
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
      { name = "rke2_cilium", proto = "icmp", port = "-1" },
    ]
  }

  # For each server, the rules to open because it is a member of a kube cluster (from the flavor)
# TODO Chez OVH, un security-group "kube-<kube_name>-<region>"
# On ajoutera ce security-group à tous les serveurs qui participent à ce kube
  # eg: <server_name> => [ { name, proto, from, port} ... ]
  kube_internal_rules_for_server = {
    for server_name, server in var.servers :
    server_name => flatten([
      for kube_name, servers in local.servers_for_kube :
      contains(servers, server_name) ? [
        for rule in local.rules_for_kube_flavor[var.servers[kube_name].kube_flavor] :
        {
          name  = "kube_trafic_${kube_name}_${rule.name}"
          proto = rule.proto
          from  = "kube:${kube_name}"
          port  = rule.port
        }
      ] : []
    ])
  }

  ###
  ### Now, we can compute the rules to be applied for each server
  ###

  # For each server, all the rules to be applied (to make one security group for each server)
  # - rules_for_all : applied to each server
  # - rules_for_role for each role of the server
  # - rules_for_kube if that server is part of a kube cluster
  # Those rules are using 'from'
  # eg: <server_name> => [ { name, proto, from, port } ... ]
  rules_for_server = {
    for server_name, server in var.servers:
    server_name => flatten([
      local.rules_for_all,
      [for role in server.roles :
        local.rules_for_role[role]
      ],
      contains(server.roles, "kube") ? local.rules_for_kube[server_name] : [],
      contains(server.roles, "kube_worker") ? local.rules_for_kube[server.control_plane] : []
    ])
  }

  ###
  ### Now, we can compute iprules from rules
  ###

  # 1. rules_for_all -> iprules_for_all
  iprules_for_all = [
    for rule in local.rules_for_all: {
      port      = rule.port
      proto     = rule.proto
      ip_ranges = contains(keys(local.all_ip_ranges), rule.from) ? local.all_ip_ranges[rule.from] : [rule.from]
    }
  ]

  # 2. rules_for_roles -> iprules_for_role
  iprules_for_role = {
    for role_name, rules in local.rules_for_role :
    role_name => [
      for rule in rules: {
        port      = rule.port
        proto     = rule.proto
        ip_ranges = contains(keys(local.all_ip_ranges), rule.from) ? local.all_ip_ranges[rule.from] : [rule.from]
      }
    ]
  }

  # 3. rules_for_kube -> iprules_for_kube
  iprules_for_kube = {
    for kube_name, rules in local.rules_for_kube :
    kube_name => [
      for rule in rules: {
        port      = rule.port
        proto     = rule.proto
        ip_ranges = contains(keys(local.all_ip_ranges), rule.from) ? local.all_ip_ranges[rule.from] : [rule.from]
      }
    ]
  }

  # 4. rules_for_server -> iprules_for_server
  iprules_for_server = {
    for server_name, rules in local.rules_for_server :
    server_name => [
      for rule in rules: {
        port      = rule.port
        proto     = rule.proto
        ip_ranges = contains(keys(local.all_ip_ranges), rule.from) ? local.all_ip_ranges[rule.from] : [rule.from]
      }
    ]
  }

###   # For each server, the list of rules to be applied
###   # - rules_for_all : applied to each server
###   # - rules_for_role for each role of the server
###   # - kube_services_rules_for_server : rules for the kube_app running on that server
###   # - kube_internal_rules_for_server : rules for the kube cluser involving that server
###   # Those rules are using 'from'
###   # eg: <server_name> => [ { name, proto, from, port } ... ]
###   server_rules_1 = {
###     for name, server in var.servers :
###     name => flatten([
###       local.rules_for_all,
###       [for role in server.roles :
###         local.rules_for_role[role]
###       ],
###       local.kube_services_rules_for_server[name],
###       local.kube_internal_rules_for_server[name],
###     ])
###   }
###   # We transform 'from' into 'ip_ranges'
###   # eg: <server_name> => [ { name, proto, ip_ranges, port } ... ]
###   server_rules_2 = {
###     for name, rules in local.server_rules_1 :
###     name => [
###       for rule in rules : {
###         port      = rule.port
###         proto     = rule.proto
###         ip_ranges = contains(keys(local.all_ip_ranges), rule.from) ? local.all_ip_ranges[rule.from] : [rule.from]
###       }
###     ]
###   }

  ###
  ### Now, we can compute the sgrules from the iprules
  ###

  # The rules for a given port are concatenated (merge the ip_ranges) and de-duplicated
  # The result is a map saying which rules are to be applied for a security-group

  # 1. iprules_for_all -> sgrules_for_all
  sgrules_for_all = distinct([
    for rule in local.iprules_for_all : {
      port      = rule.port
      ip_ranges = distinct(flatten([
        for y in local.iprules_for_all:
        y.proto == rule.proto && y.port == rule.port ? [y.ip_ranges] : []
      ]))
      proto     = rule.proto
    }
  ])

  # 2. iprules_for_role -> sgrules_for_role
  sgrules_for_role = {
    for role_name, rules in local.iprules_for_role :
    role_name => distinct([
      for rule in rules : {
        port = rule.port
        ip_ranges = distinct(flatten([
          for y in rules :
          y.proto == rule.proto && y.port == rule.port ? [y.ip_ranges] : []
        ]))
        proto = rule.proto
      }
    ])
  }

  # 3. iprules_for_kube -> sgrules_for_kube
  sgrules_for_kube = {
    for kube_name, rules in local.iprules_for_kube :
    kube_name => distinct([
      for rule in rules : {
        port = rule.port
        ip_ranges = distinct(flatten([
          for y in rules :
          y.proto == rule.proto && y.port == rule.port ? [y.ip_ranges] : []
        ]))
        proto = rule.proto
      }
    ])
  }

  # 4. sgrules_for_server
  # eg: <server_name> => [ { proto, ip_ranges, port } ... ]
  sgrules_for_server = {
    for name, rules in local.iprules_for_server :
    name => distinct([
      for rule in rules : {
        port = rule.port
        ip_ranges = distinct(flatten([
          for y in rules :
          y.proto == rule.proto && y.port == rule.port ? [y.ip_ranges] : []
        ]))
        proto = rule.proto
      }
    ])
  }

}

### output "all_roles" {
###   value = local.all_roles
### }
### 
### output "all_kubes" {
###   value = local.all_kubes
### }
### 
### output "servers_for_kube" {
###   value = local.servers_for_kube
### }

output "rules_for_kube" {
  value = local.rules_for_kube
}

output "rules_for_server" {
  value = local.rules_for_server
}

output "sgrules_for_server" {
  value = local.sgrules_for_server
}

