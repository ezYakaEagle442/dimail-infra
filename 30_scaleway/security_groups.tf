resource "scaleway_instance_security_group" "sg_server" {
  for_each = local.sgrules_for_server
  project_id              = var.project_id
  inbound_default_policy  = "drop"
  outbound_default_policy = "accept"
  enable_default_security = false
  zone                    = var.regions[var.networks[var.servers[each.key].network].region]

  dynamic "inbound_rule" {
    for_each = merge(flatten([
      for rule in each.value: [
        for idx, cidr in rule.ip_ranges: {
          "${rule.name}.${idx}" = {
            action     = "accept"
            port_range = strcontains(rule.port, "-") ? rule.port : "${rule.port}-${rule.port}"
            ip_range   = cidr
            protocol   = upper(rule.proto)
          }
        }
      ]
    ])...)
    content {
      action     = inbound_rule.value.action
      protocol   = inbound_rule.value.protocol
      port_range = inbound_rule.value.protocol == "ICMP" ? null : inbound_rule.value.port_range
      ip_range   = inbound_rule.value.ip_range
    }
  }
#  inbound_rule {
#    action   = "accept"
#    port     = "22"
#    ip_range = local.my_ip
#  }
#
#  inbound_rule {
#    action = "accept"
#    port   = "80"
#  }
#
#  inbound_rule {
#    action = "accept"
#    port   = "443"
#  }
}

