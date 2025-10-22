# Null ressources to triger replacement on DNS records when changing the zone
resource "null_resource" "trigger_zone" {
  for_each  = { "host": var.host_domain, "tech": var.tech_domain }
  triggers = {
    key = each.value
  }
}

# Le domaine host
# Associé à l'IP publique, et au nom court de la machine (backup)

resource "ovh_domain_zone_record" "host_A" {
  for_each  = { for key, value in local.servers : "${value.hostname}" => value }
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = each.value.hostname
  fieldtype = "A"
  ttl       = var.ttl
  target    = each.value.public_ip
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

# Le domaine host.priv
# Associé à l'IP privée secondaire (172.21.x.x, celle qui est cross-région), et au nom
# court de la machine (backup)

resource "ovh_domain_zone_record" "private_host_A" {
  for_each  = local.servers
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = "${each.value.hostname}.priv"
  fieldtype = "A"
  ttl       = var.ttl
  target    = local.server_private_ip[each.key]
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

# Le domaine technique

resource "ovh_domain_zone_record" "technical_A_record" {
  for_each  = {for item in local.a_records_for_tech_domain: item.name => item }
  zone      = data.ovh_domain_zone.tech_domain.name
  subdomain = each.value.subdomain
  fieldtype = "A"
  ttl       = var.ttl
  target    = each.value.ipv4
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["tech"]
    ]
  }
}

resource "ovh_domain_zone_record" "host_A_record" {
  for_each  = {for item in local.a_records_for_host_domain: item.name => item }
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = each.value.subdomain
  fieldtype = "A"
  ttl       = var.ttl
  target    = each.value.ipv4
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

# SPF Configuration pour le domaine technique

resource "ovh_domain_zone_record" "technical_SPF_include" {
  zone      = data.ovh_domain_zone.tech_domain.name
  subdomain = "_spf"
  fieldtype = "TXT"
  ttl       = var.ttl
  target    = local.spf_record
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["tech"]
    ]
  }
}


# On traite testing.<host_domain> comme un domaine client, avec webmail

resource "ovh_domain_zone_record" "client_testing_CNAME_record" {
  for_each  = toset(["imap", "smtp", "webmail"])
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = "${each.value}.testing"
  fieldtype = "CNAME"
  ttl       = var.ttl
  target    = "${each.value}.${data.ovh_domain_zone.tech_domain.name}."
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "client_testing_MX_record" {
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = "testing"
  fieldtype = "MX"
  ttl       = var.ttl
  target    = "10 mx.${data.ovh_domain_zone.tech_domain.name}."
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "client_testing_SPF_record" {
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = "testing"
  fieldtype = "TXT"
  ttl       = var.ttl
  target    = "\"v=spf1 include:_spf.${data.ovh_domain_zone.tech_domain.name} -all\""
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

data "local_file" "dkim_testing" {
  filename = "${var.config_path}/assets/dkim_keys/testing.${var.host_domain}_${var.dkim_selector}.txt"
}

locals {
  raw_dkim_testing = data.local_file.dkim_testing.content
  strings_dkim_testing = flatten(regexall("\"(.*?)\"", local.raw_dkim_testing))
  dkim_testing = join("", local.strings_dkim_testing)
}

resource "ovh_domain_zone_record" "client_testing_DKIM_record" {
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = "${var.dkim_selector}._domainkey.testing"
  fieldtype = "TXT"
  ttl       = var.ttl
  target    = local.dkim_testing
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

# On traite system.<host_domain> comme un domaine client, sans webmail

resource "ovh_domain_zone_record" "client_system_CNAME_record" {
  for_each  = toset(["imap", "smtp"])
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = "${each.value}.system"
  fieldtype = "CNAME"
  ttl       = var.ttl
  target    = "${each.value}.${data.ovh_domain_zone.tech_domain.name}."
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "client_system_MX_record" {
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = "system"
  fieldtype = "MX"
  ttl       = var.ttl
  target    = "10 mx.${data.ovh_domain_zone.tech_domain.name}."
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "client_system_SPF_record" {
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = "system"
  fieldtype = "TXT"
  ttl       = var.ttl
  target    = "\"v=spf1 include:_spf.${data.ovh_domain_zone.tech_domain.name} -all\""
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

data "local_file" "dkim_system" {
  filename = "${var.config_path}/assets/dkim_keys/system.${var.host_domain}_${var.dkim_selector}.txt" 
}

locals {
  raw_dkim_system = data.local_file.dkim_system.content
  strings_dkim_system = flatten(regexall("\"(.*?)\"", local.raw_dkim_system))
  dkim_system = join("", local.strings_dkim_system)
}

resource "ovh_domain_zone_record" "client_system_DKIM_record" {
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = "${var.dkim_selector}._domainkey.system"
  fieldtype = "TXT"
  ttl       = var.ttl
  target    = local.dkim_system
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

# We make a CNAME in host_domain for k8s

locals {
  apps_dns = merge([
    for app_name, app in var.kube_apps:
      contains(local.all_kubes, app.kube) ?
        { "${app_name}.${app.app}" : "webmail.${var.tech_domain}.",
          "${app_name}.${app.app}.priv" : "${app.kube}.priv.${var.host_domain}." } :
        { "${app_name}.${app.app}" : app.kube }
  ]...)

}

resource "ovh_domain_zone_record" "apps" {
  for_each  = local.apps_dns
  zone      = data.ovh_domain_zone.host_domain.name
  subdomain = each.key
  fieldtype = "CNAME"
  ttl       = var.ttl
  target    = each.value
}

