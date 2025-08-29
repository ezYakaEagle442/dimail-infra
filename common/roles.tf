locals {
  # FIXME - C'est la liste de tous les rôles utilisés dans la config.
  # Ca devrait plutôt être la liste de tous les rôles connus (qu'ils soient présent ou pas...)
  roles = toset(flatten([for name, server in var.servers : server.roles]))

  # FIXME Duplicate. Use local.servers_for_role.
  # Pour chaque rôle, la liste des machines qui ont ce rôle là.
  servers_by_role = {
    for role in local.roles :
    role => [for name, server in var.servers : name if contains(var.servers[name].roles, role)]
  }

# FIXME Should be 'all_role_names' ?
  # All the roles
  # eg: [ <role_name>, <role_name>... ]
  all_roles = keys(local.mandatory_rules_for_role)

  # For each role, the servers having this role
  # eg: <role_name> => [ <server_name>, <server_name>... ]
  servers_for_role = {
    for role in local.all_roles :
    role => [for name, server in var.servers : name if contains(var.servers[name].roles, role)]
  }

}

