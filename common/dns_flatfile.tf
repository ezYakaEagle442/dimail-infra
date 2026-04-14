# Locals take from common/dns.tf
# - local.a_records_for_tech_domain
# - local.a_records_for_host_domain

### resource "ovh_domain_zone_record" "techdomain_record" {
###   for_each  = { for item in local.a_records_for_tech_domain : item.name => item }
###   zone      = data.ovh_domain_zone.technical.name
###   subdomain = each.value.subdomain
###   fieldtype = "A"
###   ttl       = var.ttl
###   target    = each.value.ipv4
### }

output "techdomain_record" {
  value = local.a_records_for_tech_domain
}

### 
### resource "ovh_domain_zone_record" "spf_record" {
###   zone      = data.ovh_domain_zone.technical.name
###   subdomain = "_spf"
###   fieldtype = "TXT"
###   ttl       = var.ttl
###   target    = "${local.spf_record}"
### }

output "spf_record" {
  value = local.spf_record
}

### 
### resource "ovh_domain_zone_record" "hostdomain_record" {
###   for_each  = { for item in local.a_records_for_host_domain : item.name => item }
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = each.value.subdomain
###   fieldtype = "A"
###   ttl       = var.ttl
###   target    = each.value.ipv4
### }

output "hostdomain_record" {
  value = local.a_records_for_host_domain
}

### # Me make "testing.<host_domain>" a valid client domain
### 
### resource "ovh_domain_zone_record" "as_a_client_CNAME" {
###   for_each  = toset(["webmail", "imap", "smtp"])
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = "${each.value}.testing"
###   fieldtype = "CNAME"
###   ttl       = var.ttl
###   target    = "${each.value}.${data.ovh_domain_zone.technical.name}."
### }
### 
### resource "ovh_domain_zone_record" "as_a_client_MX" {
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = "testing"
###   fieldtype = "MX"
###   ttl       = var.ttl
###   target    = "10 mx.${data.ovh_domain_zone.technical.name}."
### }
### 
### resource "ovh_domain_zone_record" "as_a_client_SPF" {
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = "testing"
###   fieldtype = "TXT"
###   ttl       = var.ttl
###   target    = "\"v=spf1 include:_spf.${data.ovh_domain_zone.technical.name} -all\""
### }
### 
### resource "ovh_domain_zone_record" "as_a_client_DKIM" {
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = "${var.dkim_selector}._domainkey.testing"
###   fieldtype = "TXT"
###   ttl       = var.ttl
###   target    = "\"${local.dkim_testing}\""
### }
### 
### 
### # Me make "system.<host_domain>" a valid client domain
### 
### resource "ovh_domain_zone_record" "system_CNAME" {
###   for_each  = toset(["imap", "smtp"])
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = "${each.value}.system"
###   fieldtype = "CNAME"
###   ttl       = var.ttl
###   target    = "${each.value}.${data.ovh_domain_zone.technical.name}."
### }
### 
### resource "ovh_domain_zone_record" "system_MX" {
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = "system"
###   fieldtype = "MX"
###   ttl       = var.ttl
###   target    = "10 mx.${data.ovh_domain_zone.technical.name}."
### }
### 
### resource "ovh_domain_zone_record" "system_SPF" {
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = "system"
###   fieldtype = "TXT"
###   ttl       = var.ttl
###   target    = "\"v=spf1 include:_spf.${data.ovh_domain_zone.technical.name} -all\""
### }
### 
### resource "ovh_domain_zone_record" "system_DKIM" {
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = "${var.dkim_selector}._domainkey.system"
###   fieldtype = "TXT"
###   ttl       = var.ttl
###   target    = local.dkim_system
### }
### 
### # We make a CNAME in host_domain for k8s
### 

locals {
  apps_dns = merge([
    for app_name, app in var.kube_apps:
      contains(local.all_kubes, app.kube) ?
        { "${app_name}.${app.app}" : "webmail.${var.tech_domain}.",
          "${app_name}.${app.app}.priv" : "${app.kube}.priv.${var.host_domain}." } :
        { "${app_name}.${app.app}" : app.kube }
  ]...)
}

output "apps" {
  value = local.apps_dns
}
### 
### resource "ovh_domain_zone_record" "apps" {
###   for_each  = local.apps_dns
###   zone      = data.ovh_domain_zone.host.name
###   subdomain = each.key
###   fieldtype = "CNAME"
###   ttl       = var.ttl
###   target    = each.value
### }
