
locals {
  has_oidc = anytrue(flatten([for name, server in var.servers : can(server.ox_params) ? contains(coalesce(server.ox_params, []), "oidc") : false ]))

  public_techdomain_names_for_role = {
    "mx"         = ["mx"]
    "smtp"       = ["smtp"]
    "imap_front" = ["imap"]
    "idp"        = ["auth"]
    "webfront"   = concat(["webmail", "soap"], local.has_oidc ? ["oidc"] : [])
  }

  # a_records_for_tech_domain - Lists all the A records that should be created in var.tech_domain
  # Those records are derived from the servers roles and the local.tech_names_per_role above.
  a_records_for_tech_domain = flatten([
    for role_name, dns_names in local.public_techdomain_names_for_role :
    [ for server_name in local.servers_for_role[role_name] :
      [ for a_name in dns_names :
        {
          name      = "${server_name}-${a_name}"
          ipv4      = local.server_public_ip[server_name]
          subdomain = a_name
        }
      ]
    ]
  ])


  public_hostdomain_names_for_role = {
    "webfront" = ["api", "messagerie"]
  }
  private_hostdomain_names_for_role = {
    "smtp" = [ "smtp.priv" ]
    "mail_filter" = [ "spam.priv" ]
  }

  # a_records_for_host_domain - List all the A records that should be created in var.host_domain
  # Those records are derived from the servers roles and the local.host_names_per_role
  a_records_for_host_domain = concat(
    # 1. First, the names from the role, with public_ips
    flatten([
      for role_name, dns_names in local.public_hostdomain_names_for_role:
      [ for server_name in local.servers_for_role[role_name]:
        [ for a_name in dns_names :
          {
            name      = "${server_name}-${a_name}"
            ipv4      = local.server_public_ip[server_name]
            subdomain = a_name
          }
        ]
      ]
    ]),
  # 2. Then, the names from the role, with private_ips
    flatten([
      for role_name, dns_names in local.private_hostdomain_names_for_role:
      [ for server_name in local.servers_for_role[role_name]:
        [ for a_name in dns_names :
          {
            name      = "${server_name}-${a_name}"
            ipv4      = local.server_private_ip[server_name]
            subdomain = a_name
          }
        ]
      ]
    ]),
  # 3. Then, the public host names for servers having a public IP
    [ for server_name, server in var.servers :
      {
        name      = server_name
        ipv4      = local.server_public_ip[server_name]
        subdomain = server_name
      } if var.networks[server.network].is_public
    ],
  # 4. Then, the private host names for servers having a private IP
    [ for server_name, private_ip in local.server_private_ip :
      {
        name      = "${server_name}.priv"
        ipv4      = private_ip
        subdomain = "${server_name}.priv"
      }
    ]
  )

  spf_ips = concat(
    var.foreign_spf_ips,
    [for server_name in local.servers_by_role["smtp"] : local.server_public_ip[server_name]]
  )

  # Tech SPF should include optional `postfix_global_out_spf` when set.
  spf_ips_tech = concat(
    local.spf_ips,
    (try(var.postfix_global_out_spf, "") != "" ? [try(var.postfix_global_out_spf, "")] : [])
  )

  spf_record = "v=spf1 ${join(" ", [for ip in local.spf_ips_tech : "ip4:${ip}"])} -all"

}
