locals {
  dns_serial = formatdate("YYYYMMDDHH", timestamp())

  # Map of public and private IPs derived from vm_network
  server_public_ip = { # using the common variables
    for name, s in var.servers : name => (
      can(var.networks[s.network]) && try(var.networks[s.network].is_public, false) ? coalesce(try(s.public_ip, null), try(s.private_ip, null), local.vm_network[name].dmz_ip_v4) : ""
    )
  }
  # using the common variables (a_records_for_*_domain are produced by common/dns.tf
  # via the symlinked common_dns.tf)
  server_private_ip = { for name, s in var.servers : name => coalesce(try(s.private_ip, null), local.vm_network[name].priv1_ip_v4) }

  # Historical: tech-domain A records were derived locally here from
  # `local.public_techdomain_names_for_role`; the logic now lives in
  # common/dns.tf and we just consume `local.a_records_for_tech_domain`.
  # Kept the per-zone pivot below since the host_/tech_ split is vmware-specific.

 subdomains_for_tech_domain = distinct ( flatten ([
  for record in local.a_records_for_tech_domain : record.subdomain
 ]))
 a_entries_per_tech_domain = {
  for subdomain in local.subdomains_for_tech_domain :
    subdomain => flatten ([
      for record in local.a_records_for_tech_domain :
        record.subdomain == subdomain ? [ record.ipv4 ] : []
    ])
 }

 subdomains_for_host_domain = distinct ( flatten ([
  for record in local.a_records_for_host_domain : record.subdomain
 ]))
 a_entries_per_host_domain = {
  for subdomain in local.subdomains_for_host_domain :
    subdomain => flatten ([
      for record in local.a_records_for_host_domain :
        record.subdomain == subdomain ? [ record.ipv4 ] : []
    ])
 }

  # SPF record is provided by common/dns.tf as `local.spf_record`. Historical
  # local computation (kept for context) was:
  #   dns_spf_ips = concat(var.foreign_spf_ips,
  #     [ for s in local.servers_by_role["smtp"] : lookup(local.server_public_ip, s, "") ])
  #   dns_spf_record = "\"v=spf1 ${join(" ", [for ip in dns_spf_ips : "ip4:${ip}"])} -all\""

  # Filter out empty ip entries (servers in private-only networks have no public IP)
  dns_a_records_for_tech_domain_filtered = [for r in local.a_records_for_tech_domain : r if length(r.ipv4) > 0]
  # Pulled from the common variable (a_records_for_host_domain), not from a local copy.
  dns_a_records_for_host_domain_filtered = [for r in local.a_records_for_host_domain : r if length(r.ipv4) > 0]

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
    spf         = local.spf_record
    apps        = local.apps_dns
    testing     = local.testing_cnames
    system      = local.system_cnames
    dkim_testing = local.dkim_testing
    dkim_system  = local.dkim_system
    tech_domain  = var.tech_domain
    dkim_selector = var.dkim_selector
    external_mx = var.external_in_mx
    external_mx_prio = var.external_in_mx_prio
    dmarc_mail = var.dmarc_record_mail
    dmarc_policy = var.dmarc_record_policy
  })
}

resource "local_file" "zone_tech_domain" {
  filename = "${path.module}/generated-dns/${var.tech_domain}.zone"
  content  = templatefile("${path.module}/templates/zone.tech_domain.tmpl", {
    tech_domain = var.tech_domain
    ttl         = var.ttl
    serial      = local.dns_serial
    records     = local.dns_a_records_for_tech_domain_filtered
    spf         = local.spf_record
    external_mx = var.external_in_mx
    external_mx_prio = var.external_in_mx_prio
    dmarc_mail = var.dmarc_record_mail
    dmarc_policy = var.dmarc_record_policy
  })
}

output "generated_dns_files" {
  value = {
    host_zone = local_file.zone_host_domain.filename
    tech_zone = local_file.zone_tech_domain.filename
  }
}

# When `dns_provider` is set to "gandi" we push records using the
# official provider resources. This assumes the zones already exist in Gandi
# (use data.gandi_domain) — if you manage zones with Terraform, adapt as
# needed to create `gandi_livedns_domain` resources instead.
locals {
  # Only enable Gandi integration when provider is selected and both
  # host and tech domain variables are provided (non-empty). This avoids
  # invoking `data.gandi_domain` with an empty name which returns 404.
  gandi_enabled = var.dns_provider == "gandi" && var.host_domain != "" && var.tech_domain != ""

  # Derive the registered/apex zone name from provided domain variables.
  # If the user passed a full host (e.g. host.example.com) extract
  # the last two labels (example.com). This is a pragmatic fallback and
  # avoids calling the provider with a subdomain which returns 404.
  # regexall with a capture group returns a list of tuples (matches -> capture groups).
  # Extract the first match (tuple) and then the first capture within it to get a string.
  host_zone_name = try(element(element(regexall("([^.]+\\.[^.]+)$", var.host_domain), 0), 0), var.host_domain)
  tech_zone_name = try(element(element(regexall("([^.]+\\.[^.]+)$", var.tech_domain), 0), 0), var.tech_domain)
  # If the configured host/tech domain contains a sublabel (e.g. host.example.com),
  # extract that prefix so we can create records in the apex zone that include
  # the subzone label (e.g. "imap.system.host"). When no prefix is present
  # (user supplied the apex directly) the prefix is empty.
  host_zone_prefix = var.host_domain == local.host_zone_name ? "" : trimsuffix(var.host_domain, ".${local.host_zone_name}")
  tech_zone_prefix = var.tech_domain == local.tech_zone_name ? "" : trimsuffix(var.tech_domain, ".${local.tech_zone_name}")
}

data "gandi_domain" "host" {
  count = local.gandi_enabled ? 1 : 0
  name  = local.host_zone_name
}

data "gandi_domain" "tech" {
  count = local.gandi_enabled ? 1 : 0
  name  = local.tech_zone_name
}

resource "gandi_livedns_record" "host_records" {
  for_each = local.gandi_enabled ? local.a_entries_per_host_domain : {}

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "${each.key}.${local.host_zone_prefix}" : each.key
  type   = "A"
  ttl    = var.ttl
  values = each.value
}

resource "gandi_livedns_record" "tech_records" {
  #for_each = local.gandi_enabled ? { for r in local.dns_a_records_for_tech_domain_filtered : r.name => r } : {}
  for_each = local.gandi_enabled ? local.a_entries_per_tech_domain : {}

  zone   = data.gandi_domain.tech[0].id
  name   = local.tech_zone_prefix != "" ? "${each.key}.${local.tech_zone_prefix}" : each.key
  type   = "A"
  ttl    = var.ttl
  values = each.value
}

resource "gandi_livedns_record" "tech_spf" {
  count = local.gandi_enabled ? 1 : 0

  zone   = data.gandi_domain.tech[0].id
  name   = local.tech_zone_prefix != "" ? "_spf.${local.tech_zone_prefix}" : "@"
  type   = "TXT"
  ttl    = var.ttl
  values = [local.spf_record]
}

resource "gandi_livedns_record" "external_mx_host" {
  count = local.gandi_enabled && var.external_in_mx != "" ? 1 : 0

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "${local.host_zone_prefix}" : "@"
  type   = "MX"
  ttl    = var.ttl
  values = ["${var.external_in_mx_prio} ${var.external_in_mx}."]
}

resource "gandi_livedns_record" "external_mx_tech" {
  count = local.gandi_enabled && var.external_in_mx != "" ? 1 : 0

  zone   = data.gandi_domain.tech[0].id
  name   = local.tech_zone_prefix != "" ? "${local.tech_zone_prefix}" : "@"
  type   = "MX"
  ttl    = var.ttl
  values = ["${var.external_in_mx_prio} ${var.external_in_mx}."]
}

resource "gandi_livedns_record" "dmarc_host" {
  count = local.gandi_enabled && var.dmarc_record_mail != "" && var.dmarc_record_policy != "" ? 1 : 0

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "_dmarc.${local.host_zone_prefix}" : "_dmarc"
  type   = "TXT"
  ttl    = var.ttl
  values = ["\"v=DMARC1;p=${var.dmarc_record_policy};rua=mailto:${var.dmarc_record_mail};ruf=mailto:${var.dmarc_record_mail};\""]
}

resource "gandi_livedns_record" "dmarc_tech" {
  count = local.gandi_enabled && var.dmarc_record_mail != "" && var.dmarc_record_policy != "" ? 1 : 0

  zone   = data.gandi_domain.tech[0].id
  name   = local.tech_zone_prefix != "" ? "_dmarc.${local.tech_zone_prefix}" : "_dmarc"
  type   = "TXT"
  ttl    = var.ttl
  values = ["\"v=DMARC1;p=${var.dmarc_record_policy};rua=mailto:${var.dmarc_record_mail};ruf=mailto:${var.dmarc_record_mail};\""]
}


# Client-facing records (testing.<host_domain>)
resource "gandi_livedns_record" "as_a_client_cname" {
  for_each = local.gandi_enabled ? toset(["webmail", "imap", "smtp"]) : []

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "${each.value}.testing.${local.host_zone_prefix}" : "${each.value}.testing"
  type   = "CNAME"
  ttl    = var.ttl
  values = ["${each.value}.${var.tech_domain}."]
}

resource "gandi_livedns_record" "as_a_client_mx" {
  count = local.gandi_enabled ? 1 : 0

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "testing.${local.host_zone_prefix}" : "testing"
  type   = "MX"
  ttl    = var.ttl
  values = var.external_in_mx != "" ? ["10 mx.${var.tech_domain}.", "${var.external_in_mx_prio} ${var.external_in_mx}."] : ["10 mx.${var.tech_domain}."]
}

resource "gandi_livedns_record" "as_a_client_spf" {
  count = local.gandi_enabled ? 1 : 0

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "testing.${local.host_zone_prefix}" : "testing"
  type   = "TXT"
  ttl    = var.ttl
  values = ["\"v=spf1 include:_spf.${var.tech_domain} -all\""]
}

resource "gandi_livedns_record" "as_a_client_dkim" {
  count = local.gandi_enabled && local.dkim_testing != "" ? 1 : 0

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "${var.dkim_selector}._domainkey.testing.${local.host_zone_prefix}" : "${var.dkim_selector}._domainkey.testing"
  type   = "TXT"
  ttl    = var.ttl
  values = [local.dkim_testing]
}

# System records (system.<host_domain>)
resource "gandi_livedns_record" "system_cname" {
  for_each = local.gandi_enabled ? toset(["imap", "smtp"]) : []

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "${each.value}.system.${local.host_zone_prefix}" : "${each.value}.system"
  type   = "CNAME"
  ttl    = var.ttl
  values = ["${each.value}.${var.tech_domain}."]
}

resource "gandi_livedns_record" "system_mx" {
  count = local.gandi_enabled ? 1 : 0

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "system.${local.host_zone_prefix}" : "system"
  type   = "MX"
  ttl    = var.ttl
  values = var.external_in_mx != "" ? ["10 mx.${var.tech_domain}.", "${var.external_in_mx_prio} ${var.external_in_mx}."] : ["10 mx.${var.tech_domain}."]
}

resource "gandi_livedns_record" "system_spf" {
  count = local.gandi_enabled ? 1 : 0

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "system.${local.host_zone_prefix}" : "system"
  type   = "TXT"
  ttl    = var.ttl
  values = ["\"v=spf1 include:_spf.${var.tech_domain} -all\""]
}

resource "gandi_livedns_record" "system_dkim" {
  count = local.gandi_enabled && local.dkim_system != "" ? 1 : 0

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "${var.dkim_selector}._domainkey.system.${local.host_zone_prefix}" : "${var.dkim_selector}._domainkey.system"
  type   = "TXT"
  ttl    = var.ttl
  values = [local.dkim_system]
}

# K8s app CNAMEs
resource "gandi_livedns_record" "apps" {
  for_each = local.gandi_enabled ? local.apps_dns : {}

  zone   = data.gandi_domain.host[0].id
  name   = local.host_zone_prefix != "" ? "${each.key}.${local.host_zone_prefix}" : each.key
  type   = "CNAME"
  ttl    = var.ttl
  values = [each.value]
}
