
module "public_ips" {
  for_each = { for name, server in var.servers: name => server if var.networks[server.network].is_public }
  source = "./modules/floating_ip_with_reverse"

  region    = var.regions[each.value.region]
  zone      = var.technical_domain
  subdomain = each.value.reverse != null ? each.value.reverse : each.key
  ttl       = var.ttl
  tags      = [each.key, "archi-mecol", var.env_type]
}

moved {
  from = module.main_ip
  to   = module.public_ips["ox-app"]
}

moved {
  from = module.backup_ip
  to   = module.public_ips["backup"]
}

moved {
  from = module.monitor_ip
  to   = module.public_ips["monitor"]
}

