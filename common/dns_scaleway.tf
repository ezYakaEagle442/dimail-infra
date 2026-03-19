# Locals taken from common/dns.tf
# - local.a_records_for_tech_domain
# - local.a_records_for_host_domain

data "scaleway_domain_zone" "host" {
  domain = var.host_domain
  subdomain = ""
}

data "scaleway_domain_zone" "technical" {
  domain = var.tech_domain
  subdomain = ""
}

resource "scaleway_domain_record" "techdomain_record" {
  for_each = { for item in local.a_records_for_tech_domain : item.name => item }
  dns_zone = data.scaleway_domain_zone.technical.domain
  name     = each.value.subdomain
  type     = "A"
  ttl      = var.ttl
  data     = each.value.ipv4
}

resource "scaleway_domain_record" "spf_record" {
  dns_zone = data.scaleway_domain_zone.technical.domain
  name     = "_spf"
  type     = "TXT"
  ttl      = var.ttl
  data     = "${local.spf_record}"
}

resource "scaleway_domain_record" "hostdomain_record" {
  for_each = { for item in local.a_records_for_host_domain : item.name => item }
  dns_zone = data.scaleway_domain_zone.host.domain
  name     = each.value.subdomain
  type     = "A"
  ttl      = var.ttl
  data     = each.value.ipv4
}

# Me make "testing.<host_domain>" a valid client domain

resource "scaleway_domain_record" "as_a_client_CNAME" {
  for_each = toset(["webmail", "imap", "smtp"])
  dns_zone = data.scaleway_domain_zone.host.domain
  name     = "${each.value}.testing"
  type     = "CNAME"
  ttl      = var.ttl
  data     = "${each.value}.${data.scaleway_domain_zone.technical.domain}."
}

resource "scaleway_domain_record" "as_a_client_MX" {
  dns_zone = data.scaleway_domain_zone.host.domain
  name     = "testing"
  type     = "MX"
  ttl      = var.ttl
  data     = "10 mx.${data.scaleway_domain_zone.technical.domain}."
}

resource "scaleway_domain_record" "as_a_client_SPF" {
  dns_zone = data.scaleway_domain_zone.host.domain
  name     = "testing"
  type     = "TXT"
  ttl      = var.ttl
  data     = "\"v=spf1 include:_spf.${data.scaleway_domain_zone.technical.domain} -all\""
}

resource "scaleway_domain_record" "as_a_client_DKIM" {
  dns_zone = data.scaleway_domain_zone.host.domain
  name     = "${var.dkim_selector}._domainkey.testing"
  type     = "TXT"
  ttl      = var.ttl
  data     = "\"${local.dkim_testing}\""
}


### # Me make "system.<host_domain>" a valid client domain
### 
### resource "scaleway_domain_record" "system_CNAME" {
###   for_each  = toset(["imap", "smtp"])
###   dns_zone      = data.scaleway_domain_zone.host.domain
###   name = "${each.value}.system"
###   type = "CNAME"
###   ttl       = var.ttl
###   data    = "${each.value}.${data.scaleway_domain_zone.technical.domain}."
### }
### 
### resource "scaleway_domain_record" "system_MX" {
###   dns_zone      = data.scaleway_domain_zone.host.domain
###   name = "system"
###   type = "MX"
###   ttl       = var.ttl
###   data    = "10 mx.${data.scaleway_domain_zone.technical.domain}."
### }
### 
### resource "scaleway_domain_record" "system_SPF" {
###   dns_zone      = data.scaleway_domain_zone.host.domain
###   name = "system"
###   type = "TXT"
###   ttl       = var.ttl
###   data    = "\"v=spf1 include:_spf.${data.scaleway_domain_zone.technical.domain} -all\""
### }
### 
### resource "scaleway_domain_record" "system_DKIM" {
###   dns_zone      = data.scaleway_domain_zone.host.domain
###   name = "${var.dkim_selector}._domainkey.system"
###   type = "TXT"
###   ttl       = var.ttl
###   data    = local.dkim_system
### }
### 
### # We make a CNAME in host_domain for k8s
### 
### locals {
###   apps_dns = merge([
###     for app_name, app in var.kube_apps:
###       contains(local.all_kubes, app.kube) ?
###         { "${app_name}.${app.app}" : "webmail.${var.tech_domain}.",
###           "${app_name}.${app.app}.priv" : "${app.kube}.priv.${var.host_domain}." } :
###         { "${app_name}.${app.app}" : app.kube }
###   ]...)
### }
### 
### resource "scaleway_domain_record" "apps" {
###   for_each  = local.apps_dns
###   dns_zone      = data.scaleway_domain_zone.host.domain
###   name = each.key
###   type = "CNAME"
###   ttl       = var.ttl
###   data    = each.value
### }
