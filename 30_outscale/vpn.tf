resource "outscale_client_gateway" "client_gateway" {
  for_each        = var.vpn
  bgp_asn         = each.value.bgp_asn
  public_ip       = each.value.public_ip
  connection_type = each.value.connection_type
}

resource "outscale_virtual_gateway" "virtual_gateway" {
  for_each        = var.vpn
  connection_type = each.value.connection_type
}

resource "outscale_virtual_gateway_link" "virtual_gateway_link" {
  for_each           = var.vpn
  virtual_gateway_id = outscale_virtual_gateway.virtual_gateway[each.key].virtual_gateway_id
  net_id             = outscale_subnet.subnet[each.value.network].net_id
}

resource "outscale_vpn_connection" "vpn_connection" {
  for_each           = var.vpn
  client_gateway_id  = outscale_client_gateway.client_gateway[each.key].client_gateway_id
  virtual_gateway_id = outscale_virtual_gateway.virtual_gateway[each.key].virtual_gateway_id
  connection_type    = each.value.connection_type
  static_routes_only = true # might change one day…
}

locals {
  tunnel = { for name, vpn in var.vpn: name => jsondecode(
    outscale_vpn_connection.vpn_connection[name].client_gateway_configuration
  ).Tunnels[0]
  }
}

# hidden sensible output. tofu output -json vpn_information
output "vpn_information" {
  value     = { for name, vpn in var.vpn: name => {
    key = local.tunnel[name].Ike.PreSharedKey
    outside_ip = local.tunnel[name].VirtualGateway.TunnelOutside.IpAddress 
  }}
  sensitive = true
}

resource "outscale_vpn_connection_route" "static_routes" {
  for_each             = var.vpn
  vpn_connection_id    = outscale_vpn_connection.vpn_connection[each.key].vpn_connection_id
  destination_ip_range = each.value.destination_ip_range
}

resource "outscale_route_table" "vpn_route_table" {
   for_each = var.vpn
   net_id   = outscale_subnet.subnet[each.value.network].net_id
}

locals {
  vpn_routes = toset(flatten([ for vpn_name, vpn in var.vpn:
    [ for net_name, net in var.networks: {
      vpn = vpn_name
      net = net_name
    }]
  ]))
}

resource "outscale_route" "vpn_route" {
  for_each             = { for vpn in local.vpn_routes: "${vpn.vpn}_${vpn.net}" => vpn }
  route_table_id       = outscale_route_table.vpn_route_table[each.value.vpn].route_table_id
  destination_ip_range = var.vpn[each.value.vpn].destination_ip_range
  gateway_id           = outscale_virtual_gateway.virtual_gateway[each.value.vpn].virtual_gateway_id
  depends_on           = [outscale_virtual_gateway_link.virtual_gateway_link]
}
