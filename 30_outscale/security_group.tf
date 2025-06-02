locals {
  servers_roles = {
    for name, server in var.servers :
    name => {
      "roles" = [
        for role in server.roles : split(":", role)[0]
      ]
    }
  }

  all_roles = distinct(flatten([ for name, roles in local.servers_roles: roles ])

  ip_ranges_for_server = {
    for server_name, server in var.servers:
      server_name => flatten([
            "${outscale_vm[server_name].private_ip}/32"
            can(outscale_vm[server_name].public_ip) ? ["${outscale_vm[server_name].public_ip}/32"] : []
      ])
  }
  ip_ranges_for_role = { 
    for role in local.all_roles: 
      role => flatten([
        for server_name, server in var.servers:
          contains(local.server_roles[server_name], role) ? local.ip_ranges_for_server[server_name] : []
      ])
  }

  ip_ranges_for_kube_app = {
    for app_name, app in var.kube_apps:
      app_name => flatten([
        for server_name, server in local.servers:
            contains(server.role, "kube") && server_name == app.kube ? local.ip_ranges_for_server[server_name] : []
        ] + [
        for server_name, server in local.servers:
            contains(server.role, "kube_worker") && server.control_plane == app.kube ? local.ip_ranges_for_server[server_name] : []
        ]
      ])
  }
  security_groups = {
    "all" = [
      { name = "ssh", proto = "tcp", from = "bastion", port = "22" },
      { name = "ssh", proto = "tcp", from = "monitor", port = "22" },
      { name = "ssh", proto = "tcp", from = "api_server", port = "22" },
      { name = "nrpe", proto = "tcp", from = "monitor", port = "5666" },
      { name = "ping", proto = "icmp", from = "monitor", port = "-1" },
      { name = "node_exporter", proto = "tcp", from = "monitor", port = "9100" }
    ],
    "api_server" = [
      { name = "api", proto = "tcp", from = "webfront", port = "8000" },
      { name = "api", proto = "tcp", from = "monitor", port = "8000" },
      { name = "api pour ox8", proto = "tcp", from = "ox8", port = "8000" },
    ],
    "backup_mail" = [
    ],
    "backup_role" = [ # Deprecated
    ],
    "backup_sql" = [
      { name = "imap_read", proto = "tcp", from = "imap_front", port = "3306-3326" },
      { name = "imap_read", proto = "tcp", from = "imap_store", port = "3306-3326" },
      { name = "mx_read", proto = "tcp", from = "mx", port = "3306-3326" },
      { name = "mysql_monitor", proto = "tcp", from = "monitor", port = "3306-3326" },
      { name = "mysql_prom", proto = "tcp", from = "monitor", port = "9306-9326" },
      { name = "ox_read", proto = "tcp", from = "ox", port = "3306-3326" },
      { name = "ox8_read", proto = "tcp", from = "ox8", port = "3306-3326" }, 
      { name = "smtp_read", proto = "tcp", from = "smtp", port = "3306-3326" },
    ],
    "bastion" = [
      { name = "ssh", proto = "tcp", from = "0.0.0.0/0", port = 22 },
    ],
    "cert_manager" = [
      # Rsync pour copier les certificats, http(s) pour letsenscrypt
      { name = "rsync", proto = "tcp", from = "cert_user", port = "873" },
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "nginx_prom", proto = "tcp", from = "monitor", port = "9080" },
    ],
    "cert_user" = [
      # Pour les challenges letsenscrypt
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "nginx_prom", proto = "tcp", from = "monitor", port = "9080" },
    ],
    "imap_front" = [
      { name = "imap", proto = "tcp", from = "0.0.0.0/0", port = "143" },
      { name = "imaps", proto = "tcp", from = "0.0.0.0/0", port = "993" },
      { name = "pop", proto = "tcp", from = "0.0.0.0/0", port = "110" },
      { name = "pops", proto = "tcp", from = "0.0.0.0/0", port = "995" },
      { name = "sieve", proto = "tcp", from = "0.0.0.0/0", port = "4190" },
      { name = "dovecot_prom", proto = "tcp", from = "monitor", port = "9900" },
    ],
    "imap_store" = [
      { name = "imap", proto = "tcp", from = "imap_front", port = "143" },
      { name = "imaps", proto = "tcp", from = "imap_front", port = "993" },
      { name = "pop", proto = "tcp", from = "imap_front", port = "110" },
      { name = "pops", proto = "tcp", from = "imap_front", port = "995" },
      { name = "sieve", proto = "tcp", from = "imap_front", port = "4190" },
      { name = "rsync", proto = "tcp", from = "backup_mail", port = "873" },
      { name = "dovecot_prom", proto = "tcp", from = "monitor", port = "9900" },
    ],
    "ox8" = [
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "nginx_prom", proto = "tcp", from = "monitor", port = "9080" },
      { name = "http_to_kind", proto = "tcp", from = "webfront", port = "8888" },
    ],
    "keycloak" = [
      { name = "keycloak", proto = "tcp", from = "webfront", port = "8443" },
    ],
    "ldap_server" = [
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "ldap", proto = "tcp", from = "0.0.0.0/0", port = "389" },
      { name = "ldaps", proto = "tcp", from = "0.0.0.0/0", port = "636" },
      { name = "nginx_prom", proto = "tcp", from = "monitor", port = "9080" },
    ],
    "mail_filter" = [
      { name = "amavis", proto = "tcp", from = "smtp", port = "10024" },
      { name = "postfix-spam", proto = "tcp", from = "smtp", port = "783" },
      { name = "ox-spam", proto = "tcp", from = "ox", port = "783" },
    ],
    "monitor" = [
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "nginx_prom", proto = "tcp", from = "monitor", port = "9080" },
    ],
    "mx" = [
      { name = "smtp", proto = "tcp", from = "0.0.0.0/0", port = "25" },
      { name = "submission", proto = "tcp", from = "0.0.0.0/0", port = "465" },
      { name = "starttls", proto = "tcp", from = "0.0.0.0/0", port = "587" },
      { name = "postfix_prom", proto = "tcp", from = "monitor", port = "9154" },
      { name = "amavis_return", proto = "tcp", from = "mail_filter", port = "10025" },
    ],
    "ox" = [
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "ox_appsuite", proto = "tcp", from = "webfront", port = "8009" },
      { name = "hazelcast", proto = "tcp", from = "ox", port = "5705" },
      { name = "nginx_prom", proto = "tcp", from = "monitor", port = "9080" },
    ],
    "smtp" = [
      { name = "smtp", proto = "tcp", from = "0.0.0.0/0", port = "25" },
      { name = "submission", proto = "tcp", from = "0.0.0.0/0", port = "465" },
      { name = "starttls", proto = "tcp", from = "0.0.0.0/0", port = "587" },
      { name = "postfix_prom", proto = "tcp", from = "monitor", port = "9154" },
      { name = "amavis_return", proto = "tcp", from = "mail_filter", port = "10025" },
    ],
    "solr" = [
      { name = "solr", proto = "tcp", from = "imap_store", port = "8983" },
      { name = "monitoring_solr", proto = "tcp", from = "monitor", port = "8983" },
      { name = "solr_prom", proto = "tcp", from = "monitor", port = "9854" },
    ],
    "sql_master" = concat([
      { name = "mysql_ox", proto = "tcp", from = "ox", port = "3306" },
      { name = "mysql_replica", proto = "tcp", from = "sql_slave", port = "3306" },
      { name = "mysql_replica", proto = "tcp", from = "backup_sql", port = "3306" },
      { name = "mysql_monitor", proto = "tcp", from = "monitor", port = "3306" },
      { name = "mysql_k8s", proto = "tcp", from = "ox8", port = "3306" },
      { name = "mysql_prom", proto = "tcp", from = "monitor", port = "9306" },
    ], local.ox8_clusters_security_groups),
    "sql_slave" = [
      { name = "mysql_monitor", proto = "tcp", from = "monitor", port = "3306" },
      { name = "mysql_prom", proto = "tcp", from = "monitor", port = "9306" },
    ],
    "webfront" = [
      { name = "http", proto = "tcp", from = "0.0.0.0/0", port = "80" },
      { name = "https", proto = "tcp", from = "0.0.0.0/0", port = "443" },
      { name = "nginx_prom", proto = "tcp", from = "monitor", port = "9080" },
    ],
    "kube" = [
      { name = "kube_metrics", proto = "tcp", from = "monitor", port = "10250" },
    ],
    "kube_worker" = [
      { name = "kube_metrics", proto = "tcp", from = "monitor", port = "10250" },
    ],
    "kubectl" = [],
  }

  ox8_clusters_security_groups = flatten([
    for name, cluster in var.ox8_clusters: 
    [
      for cidr in cluster.sources_cidr: {
        name = name, 
        proto = "tcp", 
        from = cidr,
        port = "3306"
      }
    ]
  ])

  # On merge les security groups génériques avec les global_security_groups et les kube_security_groups
  merged_security_groups = {
    for role, rules in local.security_groups :
    role => concat(
              rules, 
              contains(keys(local.kube_targets_security_groups), role) ? local.kube_targets_security_groups[role] : [], 
              contains(keys(var.global_security_groups), role) ? var.global_security_groups[role] : [],
            )
  } 

  # Map un role vers la liste des machines (on remplace 'from = "role"' en from = [ machines ]
  rules_with_names = {
    for role, rules in local.merged_security_groups :
    role => [
      for rule in rules : {
        port  = rule.port
        proto = rule.proto
        ip_ranges = can(regex("\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}/\\d{1,2}", rule.from)) ? [rule.from] : flatten([
          for name, server in var.servers :
          contains(local.servers_roles[name].roles, rule.from) ?
            [name] : []
        ])
      }
    ]
  }

  # Map un role vers la liste des rules, comme au dessus, on a remplace 'from = "role"' en from = [ ips ]
  rules_with_ip = {
    for role, rules in local.merged_security_groups :
    role => [
      for rule in rules : {
        port  = rule.port
        proto = rule.proto
        ip_ranges = can(regex("\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}/\\d{1,2}", rule.from)) ? [rule.from] : flatten([
          for name, server in var.servers :
          contains(local.servers_roles[name].roles, rule.from) ?
          flatten(["${outscale_vm.hosts[name].private_ip}/32",
            var.networks[var.servers[name].network].is_public ? ["${outscale_vm.hosts[name].public_ip}/32"] : []
          ]) : []
        ])
      }
    ]
  }
  # Map un nom de serveur vers la liste de toutes les rules applicables
  server_rules_1 = {
    for name, server in var.servers :
    name => flatten([
      local.rules_with_ip["all"], [
        for role in local.servers_roles[name].roles :
        [
          local.rules_with_ip[role]
        ] 
      ], local.kube_services_rules_for_server[name],
         can(local.rules_for_k3s_servers[name]) ? local.rules_for_k3s_servers[name] : [],
         can(local.rules_for_rke2_servers[name]) ? local.rules_for_rke2_servers[name] : [],
         can(local.rules_from_kubectl[name]) ? local.rules_from_kubectl[name] : [],
    ])
  }
  # Map un nom de serveur vers une liste des rules, pour chaque rule on reprend toutes les IP sources admises. Et on deduplique partout.
  server_rules = {
    for name, rules in local.server_rules_1 :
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

  # Map un rôle vers une liste de rules pour autoriser les kube_apps à accéder à leurs targets
  kube_targets_security_groups = {
    for role, local_rules in local.security_groups: role => flatten([
	for app, target_rules in local.targets_rules_for_kube_app: 
           can(target_rules[role]) ? [target_rules[role]] : []
    ])
  } 

  # Map les control_plane vers les kube_apps qui les concernent
  kube_apps_for_control_plane = {
    for server_name, server in var.servers: 
      server_name => [
        for app_name, app in var.kube_apps: flatten([
	  app.kube == server_name ? [app_name] : []
	])
      ]
  }

  # Map les workers vers les kube_apps depuis le control_plane
  kube_apps_for_worker = {
    for server_name, server in var.servers:
      server_name => server.control_plane != null ? local.kube_apps_for_control_plane[server.control_plane] : []
  }

  # Réunit control_planes et workers dans une map commune
  kube_apps_for_server = {
    for server_name, server in var.servers:
      server_name => flatten(concat(
        local.kube_apps_for_worker[server_name], local.kube_apps_for_control_plane[server_name]
      ))
  }

  # Map chaque kube_app vers une liste de rules avec ip
  targets_rules_for_kube_app = { 
    for app_name, app in var.kube_apps: app_name => {
      for target in app.targets: 
        split(":", target)[0] => concat([ 
          for server_name, apps in local.kube_apps_for_server:
            flatten(contains(apps, app_name) ? [{
              name = "kube_${app_name}_from_${server_name}", 
              proto = "tcp",
              from = "${outscale_vm.hosts[server_name].private_ip}/32",
              port = split(":", target)[1]
            }, {
              name = "kube_${app_name}_from_${server_name}",
              proto = "tcp",
              from = "${outscale_vm.hosts[server_name].public_ip}/32",
              port = split(":", target)[1]
            }] : [])
        ]...)
      }
  }  

  # Map chaque server vers une liste de rules avec ip à partir des services des kube_apps
  kube_services_rules_for_server = {
    for to_server_name, kube_apps in local.kube_apps_for_server: 
      to_server_name => flatten([
        for from_server_name, from_server in var.servers: [ 
	  for app_name, app in var.kube_apps: [
            for service in app.services: [
              contains(kube_apps, app_name) && contains(local.servers_roles[from_server_name].roles, split(":", service)[0]) ? [{
                "name" = "kube_${app_name}_from_${from_server_name}",
                "proto" = "tcp",
                "ip_ranges" = ["${outscale_vm.hosts[from_server_name].private_ip}/32", "${outscale_vm.hosts[from_server_name].public_ip}/32"],
                "port" = split(":", service)[1]}] : [] 
            ]
          ]
        ]			
      ])
    }
  
  # Map vers les serveurs de chaque clusters k3s
  servers_for_k3s = merge(flatten([
    for kube_name, kube in var.servers: 
      contains(kube.roles, "kube") && kube.kube_flavor == "k3s" ? [{ "${kube_name}": flatten(concat([kube_name], [
        for worker_name, worker in var.servers: 
          worker["control_plane"] == kube_name ? [worker_name] : []
      ]))}] : []])...)

  # Map vers les serveurs de chaque cluster rke2
  servers_for_rke2 = merge(flatten([
    for kube_name, kube in var.servers:
      contains(kube.roles, "kube") && kube.kube_flavor == "rke2" ? [{ "${kube_name}": flatten(concat([kube_name], [
        for worker_name, worker in var.servers:
          worker["control_plane"] == kube_name ? [worker_name] : []
      ]))}] : []])...)

  rules_for_k3s_servers = merge(flatten([ 
    for kube, servers in local.servers_for_k3s: {
      for to_server in servers:  
        to_server => [
           for from_server in servers: from_server == to_server ? [] : [{
               "name" = "kube_trafic_${to_server}_${from_server}_api"
               "proto" = "tcp",
               "ip_ranges"= ["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "6443"
             },{
               "name" = "kube_trafic_${to_server}_${from_server}_flannel"
               "proto" = "udp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "8472" 
             },{
               "name" = "kube_trafic_${to_server}_${from_server}_flannel"
               "proto" = "udp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "51820-51821"
             },{
               "name" = "kube_trafic_${to_server}_${from_server}_etcd"
               "proto" = "tcp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "2379-2380"
             },{
               "name" = "kube_trafic_${to_server}_${from_server}_registry"
               "proto" = "tcp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "5001" 
             }
           ]
        ]
      } 
    ])...)

  rules_for_rke2_servers = merge(flatten([  
    for kube, servers in local.servers_for_rke2: {
      for to_server in servers:
        to_server => [
           for from_server in servers: from_server == to_server ? [] : [{
               "name" = "kube_trafic_${to_server}_${from_server}_api"
               "proto" = "tcp",
               "ip_ranges"= ["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "6443"
             },{
               "name" = "kube_tafic_${to_server}_${from_server}_rke2_supervisor"
               "proto" = "tcp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "9345"
             },{
               "name" = "kube_tafic_${to_server}_${from_server}_rke2_metrics"
               "proto" = "tcp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "10250"
             },{
               "name" = "kube_trafic_${to_server}_${from_server}_etcd"
               "proto" = "tcp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "2379-2381"
             },{
               "name" = "kube_tafic_${to_server}_${from_server}_rke2_nodeport"
               "proto" = "tcp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "30000-32767"
             },{
               "name" = "kube_tafic_${to_server}_${from_server}_rke2_cilium"
               "proto" = "tcp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "4240"
             },{
               "name" = "kube_tafic_${to_server}_${from_server}_rke2_cilium"
               "proto" = "udp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "8472"
             },{
               "name" = "kube_tafic_${to_server}_${from_server}_rke2_cilium"
               "proto" = "udp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "51871"
             },{
               "name" = "kube_tafic_${to_server}_${from_server}_rke2_cilium"
               "proto" = "icmp",
               "ip_ranges"=["${outscale_vm.hosts[from_server].private_ip}/32"],
               "port"= "-1"
             }
           ]
        ]
      } 
    ])...)

  rules_from_kubectl = merge(flatten([
    for kubectl_name, kubectl_server in var.servers : [
      for kube_name, kube_server in var.servers :
        contains(kubectl_server.kubes == null ? [] : kubectl_server.kubes, kube_name) ? {
          "${kube_name}" = [{
            "name" = "kubectl_${kubectl_name}_to_${kube_name}_api"
            "proto" = "tcp",
            "ip_ranges"= ["${outscale_vm.hosts[kubectl_name].private_ip}/32"],
            "port"= "6443"
          }]} : {} 
      ]
    ])...)
}

resource "outscale_security_group" "sg_server" {
  for_each    = { for name, server in var.servers : name => server }
  description = "security group for virtual machine ${each.key}"
  net_id      = outscale_net.network.id
  dynamic "tags" {
    for_each = var.global_tags
    content {
      key   = tags.key
      value = tags.value
    }
  }
}

resource "outscale_security_group_rule" "server_rules" {
  for_each          = local.server_rules
  flow              = "Inbound"
  security_group_id = outscale_security_group.sg_server[each.key].security_group_id
  dynamic "rules" {
    for_each = { for idx, rule in each.value : tostring(idx) => rule }
    content {
      from_port_range = rules.value.port != "-1" && strcontains(rules.value.port, "-") ? split("-", rules.value.port)[0] : rules.value.port
      to_port_range   = rules.value.port != "-1" && strcontains(rules.value.port, "-") ? split("-", rules.value.port)[1] : rules.value.port
      ip_protocol     = rules.value.proto
      ip_ranges       = sort(rules.value.ip_ranges)
    }
  }
}


