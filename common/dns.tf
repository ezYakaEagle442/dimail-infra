
locals {
  has_oidc = anytrue(flatten([for name, server in var.servers : can(server.ox_params) ? contains(coalesce(server.ox_params, []), "oidc") : false ]))

  tech_names_per_role = {
    "mx"         = ["mx"]
    "smtp"       = ["smtp"]
    "imap_front" = ["imap"]
    "webfront"   = concat(["webmail", "soap"], local.has_oidc ? ["oidc"] : [])
  }

# FIXME
# Pour pouvoir mettre en commun ce code, il faut:
# - un moyen commun de trouver l'IP publique d'une machine
# - normaliser la différence entre var.servers et local.servers (copie locale dans le code ovh)
# - comprendre pourquoi dans les serveurs du réseau de backup on ne prend pas les rôles... sans doute un reliquat de trucs crades

#  records_per_server_tech = flatten([
#    for name, server in var.servers :
#    [for role in(server.network == "backup" ? [] : server.roles) :
#      [for a_name in can(local.tech_names_per_role[role]) ? local.tech_names_per_role[role] : [] :
#        {
#          name      = "${name}-${a_name}"
#          public_ip = outscale_public_ip.public_ips[name].public_ip
#          subdomain = a_name
#        }
#      ]
#    ]
#  ])
  host_names_per_role = {
    "webfront" = ["api", "messagerie"]
  }

# FIXME - Idem que pour le domaine tech
#  records_per_server_host = flatten([
#    for name, server in var.servers :
#    [for role in(server.network == "backup" ? [] : server.roles) :
#      [for a_name in can(local.host_names_per_role[role]) ? local.host_names_per_role[role] : [] :
#        {
#          name      = "${name}-${a_name}"
#          public_ip = outscale_public_ip.public_ips[name].public_ip
#          subdomain = a_name
#        }
#      ]
#    ]
#  ])
# FIXME
# Pour pouvoir mettre en commun, il faudrait une façon commune de trouve l'IP publique d'une machine.

#  spf_ips = concat(var.foreign_spf_ips, [for server in local.servers_by_role["smtp"] : outscale_public_ip.public_ips[server].public_ip])
#  spf     = "\"v=spf1 ${join(" ", [for ip in local.spf_ips : "ip4:${ip}"])} -all\""
}


