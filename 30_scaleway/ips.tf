
resource "scaleway_instance_ip" "public_ip" {
  for_each = { for name, server in var.servers: name => server if var.networks[server.network].is_public }
  zone = var.regions[var.networks[each.value.network].region]
  project_id = var.project_id
}

resource "scaleway_ipam_ip" "private_ip" {
  for_each = var.servers
  source {
    private_network_id = scaleway_vpc_private_network.priv_net[each.value.network].id
  }
  region = local.scw_regions[var.networks[each.value.network].region]
  address = local.server_private_ip[each.key]
  project_id = var.project_id
}

# resource "scaleway_instance_ip" "private_ip" {
#   for_each = var.servers
#   project_id = var.project_id
# }

