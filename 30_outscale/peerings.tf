resource "outscale_net_peering" "peering" {
  for_each        = { for pair in var.peerings : "${pair[0]}_${pair[1]}" => { a = pair[0], b = pair[1] } }
  accepter_net_id = outscale_net.network[each.value.b].net_id
  source_net_id   = outscale_net.network[each.value.a].net_id
}

resource "outscale_net_peering_acceptation" "accept" {
  for_each       = { for pair in var.peerings : "${pair[0]}_${pair[1]}" => { a = pair[0], b = pair[1] } }
  net_peering_id = outscale_net_peering.peering[each.key].net_peering_id
}

resource "outscale_route" "direct" {
  for_each             = { for pair in var.peerings : "${pair[0]}_${pair[1]}" => { a = pair[0], b = pair[1] } }
  net_peering_id       = outscale_net_peering.peering[each.key].id
  destination_ip_range = outscale_subnet.subnet[each.value.b].ip_range
  route_table_id       = outscale_route_table.route[each.value.a].route_table_id
}

resource "outscale_route" "reverse" {
  for_each             = { for pair in var.peerings : "${pair[0]}_${pair[1]}" => { a = pair[0], b = pair[1] } }
  net_peering_id       = outscale_net_peering.peering[each.key].id
  destination_ip_range = outscale_subnet.subnet[each.value.a].ip_range
  route_table_id       = outscale_route_table.route[each.value.b].route_table_id
}

