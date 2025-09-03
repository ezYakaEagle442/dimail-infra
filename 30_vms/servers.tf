# As described in common/servers.tf :

locals {
  # Those locals are to be computed in the provider-specific part.

  # For each server having a public_ip:
  # server_public_ip[<server_name>] = "1.2.3.4"
  # server_public_ip[<server_name>] = "" if not a public_ip server
  server_public_ip = {
    for server_name, server in var.servers :
      server_name => var.networks[server.network].is_public ? local.servers[server_name].public_ip : ""
  }

  # For each server having a private ip (that is, all servers):
  # server_private_ip[<server_name>] = "1.2.3.4"
  server_private_ip = {
    for server_name, server in var.servers :
      server_name => local.private_ips[server_name]
#      server_name => openstack_networking_port_v2.backnet[server_name].all_fixed_ips[0]
  }
}
