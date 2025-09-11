resource "scaleway_vpc_private_network" "priv_net" {
  for_each = var.networks

  name = "Private network ${each.key}"
  project_id = var.project_id
  vpc_id = scaleway_vpc.dimail.id
  region = local.root_region # var.regions[each.value.region]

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

