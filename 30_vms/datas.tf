data "ovh_domain_zone" "tech_domain" {
  name = var.tech_domain
}

data "ovh_domain_zone" "host_domain" {
  name = var.host_domain
}

