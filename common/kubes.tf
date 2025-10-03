locals {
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

  # List of the kube_app types
  kube_app_types = ["ox8", "ox8-oidc"]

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

  # For each kube_app_type, all the kube_apps
  # eg: <app_type> => [ <kube_app>, <kube_app>... ]
  kube_apps_for_kube_app_type = {
    for app_type in local.kube_app_types :
    app_type => flatten([
        for app_name, app in var.kube_apps: 
        app.app == app_type ? [app] : []
    ])
  }

  # For each kube_app_type, all the servers
  # eg: <app_type> => [ <server_name>, <server_name>, <external hostname>... ]
  servers_for_kube_app_type = {
    for app_type, apps in local.kube_apps_for_kube_app_type :
    app_type => toset(flatten([
        for app in apps:
            endswith(app.kube, ".") ? [] : local.servers_for_kube[app.kube]
    ]))
  }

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

}
