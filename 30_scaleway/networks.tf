resource "scaleway_vpc_private_network" "priv_net" {
  for_each = var.networks

  name = "Private network ${each.key}"
  project_id = var.project_id
  # Le private_network est rattaché au VPC de sa region
  vpc_id = scaleway_vpc.dimail[local.scw_regions[each.value.region]].id
  # Et il faut le mettre dans la mêm region
  region = local.scw_regions[each.value.region]

  # Les machines sur les réseaux "publics" ont une IP publique, les autres
  # ont besoin d'une route par défaut pour joindre Internet
  enable_default_route_propagation = each.value.is_public ? false : true
  ipv4_subnet {
    subnet = each.value.ip_range
  }
}

# Quand un private network n'est pas public, il faut une gateway vers Internet
resource "scaleway_vpc_public_gateway" "priv_net_gw" {
  for_each = { for name, network in var.networks: name => network if ! network.is_public }

  name = "Public gateway for network ${each.key}"
  project_id = var.project_id
  zone = var.regions[each.value.region]
  type = "VPC-GW-S"
}

resource "scaleway_vpc_gateway_network" "priv_net_gw" {
  for_each = { for name, network in var.networks: name => network if ! network.is_public }

  gateway_id         = scaleway_vpc_public_gateway.priv_net_gw[each.key].id
  private_network_id = scaleway_vpc_private_network.priv_net[each.key].id
  zone = var.regions[each.value.region]
  enable_masquerade  = true
  ipam_config {
    push_default_route = true
  }
}

