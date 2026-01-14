locals {
  dns_serial = formatdate("YYYYMMDDHH", timestamp())

  # Map of public and private IPs derived from vm_network
  dns_server_public_ip = {
    for name, s in var.servers : name => (
      can(var.networks[s.network]) && try(var.networks[s.network].is_public, false) ? local.vm_network[name].dmz_ip_v4 : ""
    )
  }

  dns_server_private_ip = { for name, s in var.servers : name => local.vm_network[name].priv1_ip_v4 }

  public_techdomain_names_for_role = {
    "mx"         = ["mx"]
    "smtp"       = ["smtp"]
    "imap_front" = ["imap"]
    "webfront"   = ["webmail", "soap"]
  }

  public_hostdomain_names_for_role = {
    "webfront" = ["api", "messagerie"]
  }

  private_hostdomain_names_for_role = {
    "smtp" = [ "smtp.priv" ]
    "mail_filter" = [ "spam.priv" ]
  }

  dns_a_records_for_tech_domain = flatten([
    for role_name, dns_names in local.public_techdomain_names_for_role :
    [ for server_name in local.servers_for_role[role_name] :
      [ for a_name in dns_names :
        {
          name      = "${server_name}-${a_name}"
          ipv4      = lookup(local.dns_server_public_ip, server_name, "")
          subdomain = a_name
        }
      ]
    ]
  ])

  dns_a_records_for_host_domain = concat(
    flatten([
      for role_name, dns_names in local.public_hostdomain_names_for_role:
      [ for server_name in local.servers_for_role[role_name]:
        [ for a_name in dns_names :
          {
            name      = "${server_name}-${a_name}"
            ipv4      = lookup(local.dns_server_public_ip, server_name, "")
            subdomain = a_name
          }
        ]
      ]
    ]),
    flatten([
      for role_name, dns_names in local.private_hostdomain_names_for_role:
      [ for server_name in local.servers_for_role[role_name]:
        [ for a_name in dns_names :
          {
            name      = "${server_name}-${a_name}"
            ipv4      = lookup(local.dns_server_private_ip, server_name, "")
            subdomain = a_name
          }
        ]
      ]
    ]),
    [ for server_name, server in var.servers :
      {
        name      = server_name
        ipv4      = lookup(local.dns_server_public_ip, server_name, "")
        subdomain = server_name
      } if can(var.networks[server.network]) && try(var.networks[server.network].is_public, false)
    ],
    [ for server_name, private_ip in local.dns_server_private_ip :
      {
        name      = "${server_name}.priv"
        ipv4      = private_ip
        subdomain = "${server_name}.priv"
      }
    ]
  )

  # SPF
  dns_spf_ips = concat(
    var.foreign_spf_ips,
    [ for server_name in local.servers_by_role["smtp"] : lookup(local.dns_server_public_ip, server_name, "") ]
  )
  dns_spf_record = "\"v=spf1 ${join(" ", [for ip in local.dns_spf_ips : "ip4:${ip}"])} -all\""

  # Filter out empty ip entries
  dns_a_records_for_tech_domain_filtered = [ for r in local.dns_a_records_for_tech_domain : r if length(r.ipv4) > 0 ]
  dns_a_records_for_host_domain_filtered = [ for r in local.dns_a_records_for_host_domain : r if length(r.ipv4) > 0 ]

  # Apps CNAMEs (follow 30_vms/common_dns_ovh.tf logic)
  apps_dns = merge([
    for app_name, app in var.kube_apps:
      contains(local.all_kubes, app.kube) ?
        { "${app_name}.${app.app}" : "webmail.${var.tech_domain}.",
          "${app_name}.${app.app}.priv" : "${app.kube}.priv.${var.host_domain}." } :
        { "${app_name}.${app.app}" : app.kube }
  ]...)

  # Testing/system records
  testing_cnames = [ for name in ["webmail", "imap", "smtp"] : { subdomain = "${name}.testing" , target = "${name}.${var.tech_domain}." } ]
  system_cnames = [ for name in ["imap", "smtp"] : { subdomain = "${name}.system" , target = "${name}.${var.tech_domain}." } ]

}

data "local_file" "dkim_system" {
  count    = fileexists("${var.config_path}/assets/dkim_keys/system.${var.host_domain}_${var.dkim_selector}.txt") ? 1 : 0
  filename = "${var.config_path}/assets/dkim_keys/system.${var.host_domain}_${var.dkim_selector}.txt"
}

data "local_file" "dkim_testing" {
  count    = fileexists("${var.config_path}/assets/dkim_keys/testing.${var.host_domain}_${var.dkim_selector}.txt") ? 1 : 0
  filename = "${var.config_path}/assets/dkim_keys/testing.${var.host_domain}_${var.dkim_selector}.txt"
}

locals {
  raw_dkim_testing     = length(data.local_file.dkim_testing) > 0 ? data.local_file.dkim_testing[0].content : ""
  raw_dkim_system      = length(data.local_file.dkim_system) > 0 ? data.local_file.dkim_system[0].content : ""
  strings_dkim_testing = length(local.raw_dkim_testing) > 0 ? flatten(regexall("\"(.*?)\"", local.raw_dkim_testing)) : []
  strings_dkim_system  = length(local.raw_dkim_system) > 0 ? flatten(regexall("\"(.*?)\"", local.raw_dkim_system)) : []
  dkim_testing         = join("", local.strings_dkim_testing)
  dkim_system          = join("", local.strings_dkim_system)
}

resource "local_file" "zone_host_domain" {
  filename = "${path.module}/generated-dns/${var.host_domain}.zone"
  content  = templatefile("${path.module}/templates/zone.host_domain.tmpl", {
    host_domain = var.host_domain
    ttl         = var.ttl
    serial      = local.dns_serial
    records     = local.dns_a_records_for_host_domain_filtered
    spf         = local.dns_spf_record
    apps        = local.apps_dns
    testing     = local.testing_cnames
    system      = local.system_cnames
    dkim_testing = local.dkim_testing
    dkim_system  = local.dkim_system
    tech_domain  = var.tech_domain
    dkim_selector = var.dkim_selector
  })
}

resource "local_file" "zone_tech_domain" {
  filename = "${path.module}/generated-dns/${var.tech_domain}.zone"
  content  = templatefile("${path.module}/templates/zone.tech_domain.tmpl", {
    tech_domain = var.tech_domain
    ttl         = var.ttl
    serial      = local.dns_serial
    records     = local.dns_a_records_for_tech_domain_filtered
    spf         = local.dns_spf_record
  })
}

output "generated_dns_files" {
  value = {
    host_zone = local_file.zone_host_domain.filename
    tech_zone = local_file.zone_tech_domain.filename
  }
}
