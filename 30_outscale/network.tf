resource "outscale_net" "network" {
  for_each = tomap(var.networks)

  ip_range = each.value.ip_range

  dynamic "tags" {
    for_each = merge(
      var.global_tags,
      { Name = "network ${var.env} ${var.env_type} ${each.key}" },
      { "osc.fcu.enable_lan_security_groups" = "activated" }
    )

    content {
      key   = tags.key
      value = tags.value
    }
  }
}

resource "outscale_subnet" "subnet" {
  for_each = tomap(var.networks)

  net_id         = outscale_net.network[each.key].net_id
  ip_range       = outscale_net.network[each.key].ip_range
  subregion_name = local.regions[each.value.region]
  dynamic "tags" {
    for_each = merge(
      var.global_tags,
      { Name = "subnet ${var.env} ${var.env_type} ${each.key}" },
    )
    content {
      key   = tags.key
      value = tags.value
    }
  }
}

resource "outscale_internet_service" "internet" {
  for_each = { for name, net in var.networks : name => net if net.is_public }
}

resource "outscale_route_table" "route" {
  for_each = tomap(var.networks)
  net_id   = outscale_net.network[each.key].net_id
  dynamic "tags" {
    for_each = merge(
      var.global_tags,
      { Name = "routing table ${var.env} ${var.env_type} ${each.key}" }
    )
    content {
      key   = tags.key
      value = tags.value
    }
  }
}

resource "outscale_route_table_link" "route_link" {
  for_each       = tomap(var.networks)
  route_table_id = outscale_route_table.route[each.key].route_table_id
  subnet_id      = outscale_subnet.subnet[each.key].subnet_id
}

resource "outscale_internet_service_link" "internet_link" {
  for_each             = { for name, net in var.networks : name => net if net.is_public }
  internet_service_id = outscale_internet_service.internet[each.key].internet_service_id
  net_id              = outscale_net.network[each.key].net_id
}

resource "outscale_route" "default_route" {
  for_each             = { for name, net in var.networks : name => net if net.is_public }
  gateway_id           = outscale_internet_service.internet[each.key].internet_service_id
  destination_ip_range = "0.0.0.0/0"
  route_table_id       = outscale_route_table.route[each.key].route_table_id
}
#
#resource "outscale_route" "nat_route" {
#  destination_ip_range = "0.0.0.0/0"
#  nat_service_id       = outscale_nat_service.nat_service.nat_service_id
#  route_table_id       = outscale_route_table.route["main_priv"].route_table_id
#}
#
#resource "outscale_nat_service" "nat_service" {
#  subnet_id    = outscale_subnet.subnet["main_priv"].subnet_id
#  public_ip_id = outscale_public_ip.feu_webmail_oidc.public_ip_id
#}
#
