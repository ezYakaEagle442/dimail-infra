# Null ressources to triger replacement on DNS records when changing the zone
resource "null_resource" "trigger_zone" {
  for_each  = { "host": var.host_domain, "tech": var.technical_domain }
  triggers = {
    key = each.value
  }
}

# Le domaine host

resource "ovh_domain_zone_record" "host_A_main" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "main"
  fieldtype = "A"
  ttl       = var.ttl
  target    = module.main_ip.ip
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "host_A_backup" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "backup"
  fieldtype = "A"
  ttl       = var.ttl
  target    = module.backup_ip.ip
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "host_A_monitor" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "monitor"
  fieldtype = "A"
  ttl       = var.ttl
  target    = module.monitor_ip.ip
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "host_A_ldap" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "ldap"
  fieldtype = "A"
  ttl       = var.ttl
  target    = module.ldap_ip.ip
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}


# Le domaine technique

resource "ovh_domain_zone_record" "technical_A_record" {
  for_each  = toset(["api", "smtp", "imap", "webmail", "mx"])
  zone      = data.ovh_domain_zone.technical.name
  subdomain = each.value
  fieldtype = "A"
  ttl       = var.ttl
  target    = module.main_ip.ip
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["tech"]
    ]
  }
}

# SPF Configuration pour le domaine technique

resource "ovh_domain_zone_record" "technical_SPF_include" {
  zone      = data.ovh_domain_zone.technical.name
  subdomain = "_spf"
  fieldtype = "TXT"
  ttl       = var.ttl
  target    = "\"v=spf1 ip4:${module.main_ip.ip} ip4:${module.backup_ip.ip} -all\""
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["tech"]
    ]
  }
}


# On traite testing.<host_domain> comme un domaine client, avec webmail

resource "ovh_domain_zone_record" "client_testing_CNAME_record" {
  for_each  = toset(["imap", "smtp", "webmail"])
  zone      = data.ovh_domain_zone.host.name
  subdomain = "${each.value}.testing"
  fieldtype = "CNAME"
  ttl       = var.ttl
  target    = "${each.value}.${data.ovh_domain_zone.technical.name}."
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "client_testing_MX_record" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "testing"
  fieldtype = "MX"
  ttl       = var.ttl
  target    = "10 mx.${data.ovh_domain_zone.technical.name}."
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "client_testing_SPF_record" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "testing"
  fieldtype = "TXT"
  ttl       = var.ttl
  target    = "\"v=spf1 include:_spf.${data.ovh_domain_zone.technical.name} -all\""
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

data "local_file" "dkim_testing" {
  filename = "${var.config_path}/assets/dkim_keys/testing.${var.host_domain}_ox2024.txt"
}

locals {
  raw_dkim_testing = data.local_file.dkim_testing.content
  strings_dkim_testing = flatten(regexall("\"(.*?)\"", local.raw_dkim_testing))
  dkim_testing = join("", local.strings_dkim_testing)
}

resource "ovh_domain_zone_record" "client_testing_DKIM_record" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "ox2024._domainkey.testing"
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
  zone      = data.ovh_domain_zone.host.name
  subdomain = "${each.value}.system"
  fieldtype = "CNAME"
  ttl       = var.ttl
  target    = "${each.value}.${data.ovh_domain_zone.technical.name}."
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "client_system_MX_record" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "system"
  fieldtype = "MX"
  ttl       = var.ttl
  target    = "10 mx.${data.ovh_domain_zone.technical.name}."
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

resource "ovh_domain_zone_record" "client_system_SPF_record" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "system"
  fieldtype = "TXT"
  ttl       = var.ttl
  target    = "\"v=spf1 include:_spf.${data.ovh_domain_zone.technical.name} -all\""
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

data "local_file" "dkim_system" {
  filename = "${var.config_path}/assets/dkim_keys/system.${var.host_domain}_ox2024.txt" 
}

locals {
  raw_dkim_system = data.local_file.dkim_system.content
  strings_dkim_system = flatten(regexall("\"(.*?)\"", local.raw_dkim_system))
  dkim_system = join("", local.strings_dkim_system)
}

resource "ovh_domain_zone_record" "client_system_DKIM_record" {
  zone      = data.ovh_domain_zone.host.name
  subdomain = "ox2024._domainkey.system"
  fieldtype = "TXT"
  ttl       = var.ttl
  target    = local.dkim_system
  lifecycle {
    replace_triggered_by = [
      null_resource.trigger_zone["host"]
    ]
  }
}

