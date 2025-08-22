locals {
  # FIXME - C'est la liste de tous les rôles utilisés dans la config.
  # Ca devrait plutôt être la liste de tous les rôles connus (qu'ils soient présent ou pas...)
  roles = toset(flatten([for name, server in var.servers : server.roles]))

  # Pour chaque rôle, la liste des machines qui ont ce rôle là.
  servers_by_role = {
    for role in local.roles :
    role => [for name, server in var.servers : name if contains(var.servers[name].roles, role)]
  }
}

