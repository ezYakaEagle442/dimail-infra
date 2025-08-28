resource "outscale_security_group" "sg_server" {
  for_each    = { for name, server in var.servers : name => server }
  description = "security group for virtual machine ${each.key}"
  net_id      = outscale_net.network.id
  dynamic "tags" {
    for_each = var.global_tags
    content {
      key   = tags.key
      value = tags.value
    }
  }
}

resource "outscale_security_group_rule" "server_rules" {
  for_each          = local.sgrules_for_server
  flow              = "Inbound"
  security_group_id = outscale_security_group.sg_server[each.key].security_group_id
  dynamic "rules" {
    for_each = { for idx, rule in each.value : tostring(idx) => rule }
    content {
      from_port_range = rules.value.port != "-1" && strcontains(rules.value.port, "-") ? split("-", rules.value.port)[0] : rules.value.port
      to_port_range   = rules.value.port != "-1" && strcontains(rules.value.port, "-") ? split("-", rules.value.port)[1] : rules.value.port
      ip_protocol     = rules.value.proto
      ip_ranges       = sort(rules.value.ip_ranges)
    }
  }
}


