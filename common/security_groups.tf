locals {
  # Vocabulary :
  # - rule : symbolic names, eg : { from = "webfront:3615", port = "14-18" }
  # - iprule : symbolic names replaced by ip_ranges
  #            eg : { ip_ranges = [ '1.2.3.4/32', '10.11.12.13/32' ], port = "14-18" }
  # - sgrule : set of iprules without any duplicate entry, ready to be used to define
  #            a security group

  # For each server, the associated ip_ranges (private_ip/32 + maybe public_ip/32)
  # eg: <server_name> => [ private_ip/32, public_ip/32 ]
  ip_for_ipname = merge(flatten([
    for server_name, server in var.servers: [
      { "private_ip:${server_name}": "${local.server_private_ip[server_name]}/32" },
      var.networks[server.network].is_public ? [ { "public_ip:${server_name}": "${local.server_public_ip[server_name]}/32" } ] : []
    ]
  ])...)
  ip_ranges_for_server = {
    for server_name, server in var.servers :
    server_name => flatten([
      "private_ip:${server_name}",
      var.networks[server.network].is_public ? [ "public_ip:${server_name}" ] : []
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

  # For each kube, the ip_ranges of the associated servers
  # eg: <kube_name> => [ 1.2.3.4/32, ... ]
  ip_ranges_for_kube = {
    for kube_name, servers in local.servers_for_kube :
    kube_name => flatten([
      for server_name in servers : local.ip_ranges_for_server[server_name]
    ])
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

###   # Server names for roles or kube_app or kube or server
###   # NB : all_names and all_ip_ranges *must* contains the same keys !
###   # eg:
###   #  "role:<role_name>"     => [ <server_name>, <server_name>... ]
###   #  "kube_app:<app_name>"  => [ <server_name>, <server_name>... ]
###   #  "kube:<kube_name>"     => [ <server_name>, <server_name>... ]
###   #  "server:<server_name>" => [ <server_name> ]
###   all_names = merge(
###     {
###       for role_name, server_names in local.servers_for_role :
###       "role:${role_name}" => server_names
###       }, {
###       for app_name, server_names in local.servers_for_kube_app :
###       "kube_app:${app_name}" => server_names
###       }, {
###       for kube_name, server_names in local.servers_for_kube :
###       "kube:${kube_name}" => server_names
###       }, {
###       for server_name, ip_ranges in local.ip_ranges_for_server :
###       "server:${server_name}" => [server_name]
###     }
###   )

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

  # For each server, the list of security groups names it will use
  sgnames_for_server = {
    for server_name, server in var.servers:
    server_name => flatten([
      "sg-default",
      [for role in server.roles : "sg-role-${role}"],
      contains(server.roles, "kube") ? ["sg-kube-${server_name}"] : [],
      contains(server.roles, "kube_worker") ? ["sg-kube-${server.control_plane}"] : []
    ])
  }

  ###
  ### Now, we can compute iprules from rules
  ###

  # 1. rules_for_all -> iprules_for_all
  iprules_for_all = [
    for rule in local.rules_for_all: {
      port      = rule.port
      name      = rule.name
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
        name      = rule.name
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
        name      = rule.name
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
        name      = rule.name
        proto     = rule.proto
        ip_ranges = contains(keys(local.all_ip_ranges), rule.from) ? local.all_ip_ranges[rule.from] : [rule.from]
      }
    ]
  }

  ###
  ### Now, we can compute the sgrules from the iprules
  ###

  # The rules for a given port are concatenated (merge the ip_ranges) and de-duplicated
  # The result is a map saying which rules are to be applied for a security-group
  # The port is splitted in port_min and port_max instead of "<port_min>-<port_max>"

  # 1. iprules_for_all -> sgrules_for_all
  _sgrules_for_all = distinct([
    for rule in local.iprules_for_all : {
      port      = rule.port
      port_min  = strcontains(rule.port, "-") ? split("-", rule.port)[0] : rule.port
      port_max  = strcontains(rule.port, "-") ? split("-", rule.port)[1] : rule.port
      ip_ranges = distinct(flatten([
        for y in local.iprules_for_all:
        y.proto == rule.proto && y.port == rule.port ? [y.ip_ranges] : []
      ]))
      name      = join("/", sort(distinct(flatten([
        for y in local.iprules_for_all:
        y.proto == rule.proto && y.port == rule.port ? [y.name]: []
      ]))))
      proto     = rule.proto
    }
  ])

  sgrules_for_all = [
    for rule in local._sgrules_for_all : {
      port      = rule.port
      port_min  = rule.port_min
      port_max  = rule.port_max
      ip_ranges = [
        for ip in rule.ip_ranges:
          contains(keys(local.ip_for_ipname), ip) ? local.ip_for_ipname[ip] : ip
      ]
      name      = rule.name
      proto     = rule.proto
    }
  ]

  # 2. iprules_for_role -> sgrules_for_role
  _sgrules_for_role = {
    for role_name, rules in local.iprules_for_role :
    role_name => distinct([
      for rule in rules : {
        port = rule.port
        port_min  = strcontains(rule.port, "-") ? split("-", rule.port)[0] : rule.port
        port_max  = strcontains(rule.port, "-") ? split("-", rule.port)[1] : rule.port
        ip_ranges = distinct(flatten([
          for y in rules :
          y.proto == rule.proto && y.port == rule.port ? [y.ip_ranges] : []
        ]))
        name      = join("/", sort(distinct(flatten([
          for y in rules:
          y.proto == rule.proto && y.port == rule.port ? [y.name]: []
        ]))))
        proto = rule.proto
      }
    ])
  }

  sgrules_for_role = {
    for role_name, rules in local._sgrules_for_role:
    role_name => [
      for rule in rules : {
        port      = rule.port
        port_min  = rule.port_min
        port_max  = rule.port_max
        ip_ranges = [
          for ip in rule.ip_ranges:
            contains(keys(local.ip_for_ipname), ip) ? local.ip_for_ipname[ip] : ip
        ]
        name      = rule.name
        proto     = rule.proto
      }
    ]
  }

  # 3. iprules_for_kube -> sgrules_for_kube
  _sgrules_for_kube = {
    for kube_name, rules in local.iprules_for_kube :
    kube_name => distinct([
      for rule in rules : {
        port = rule.port
        port_min  = strcontains(rule.port, "-") ? split("-", rule.port)[0] : rule.port
        port_max  = strcontains(rule.port, "-") ? split("-", rule.port)[1] : rule.port
        ip_ranges = distinct(flatten([
          for y in rules :
          y.proto == rule.proto && y.port == rule.port ? [y.ip_ranges] : []
        ]))
        name      = join("/", sort(distinct(flatten([
          for y in rules:
          y.proto == rule.proto && y.port == rule.port ? [y.name]: []
        ]))))
        proto = rule.proto
      }
    ])
  }

  sgrules_for_kube = {
    for kube_name, rules in local._sgrules_for_kube:
    kube_name => [
      for rule in rules : {
        port      = rule.port
        port_min  = rule.port_min
        port_max  = rule.port_max
        ip_ranges = [
          for ip in rule.ip_ranges:
            contains(keys(local.ip_for_ipname), ip) ? local.ip_for_ipname[ip] : ip
        ]
        name      = rule.name
        proto     = rule.proto
      }
    ]
  }

  # 4. sgrules_for_server
  # eg: <server_name> => [ { proto, ip_ranges, port } ... ]
  _sgrules_for_server = {
    for name, rules in local.iprules_for_server :
    name => distinct([
      for rule in rules : {
        port = rule.port
        port_min  = strcontains(rule.port, "-") ? split("-", rule.port)[0] : rule.port
        port_max  = strcontains(rule.port, "-") ? split("-", rule.port)[1] : rule.port
        ip_ranges = distinct(flatten([
          for y in rules :
          y.proto == rule.proto && y.port == rule.port ? [y.ip_ranges] : []
        ]))
        name      = join("/", sort(distinct(flatten([
          for y in rules:
          y.proto == rule.proto && y.port == rule.port ? [y.name]: []
        ]))))
        proto = rule.proto
      }
    ])
  }

  sgrules_for_server = {
    for name, rules in local._sgrules_for_server :
    name => [
      for rule in rules : {
        port      = rule.port
        port_min  = rule.port_min
        port_max  = rule.port_max
        ip_ranges = [
          for ip in rule.ip_ranges:
            contains(keys(local.ip_for_ipname), ip) ? local.ip_for_ipname[ip] : ip
        ]
        name      = rule.name
        proto     = rule.proto
      }
    ]
  }

  # Used when we will have multiple security groups for each server,
  # here are the sgrules for each security group
  # eg: { '<sgname>' => [ sgrules... ], ... }
  sgrules_for_sgname = merge({
    "sg-default" = local.sgrules_for_all
  }, {
    for role in local.all_roles:
      "sg-role-${role}" => local.sgrules_for_role[role]
  }, {
    for kube in local.all_kubes:
      "sg-kube-${kube}" => local.sgrules_for_kube[kube]
  })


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

