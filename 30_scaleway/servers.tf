locals {
  server_public_ip = merge([
    for name, server in var.servers:
      var.networks[server.network].is_public ? {
        "${name}" = scaleway_instance_ip.public_ip[name].address
      } : {}
  ]...)
  server_private_ip = {
    for name, server in var.servers:
      name => cidrhost(var.networks[server.network].ip_range, server.private_ip_num)
  }
}

locals {
  servers = {
    for name, server in var.servers:
      name => server
  }
}

resource "scaleway_instance_server" "server" {
  for_each = local.servers
  name = "Server ${each.key}"
  project_id = var.project_id
  type       = can(local.sizes[each.value.size]) ? local.sizes[each.value.size] : each.value.size
  image      = data.scaleway_instance_image.images[each.value.image].id

  ip_ids = flatten([
    var.networks[each.value.network].is_public ? [ scaleway_instance_ip.public_ip[each.key].id ] : [],
  ])
  # private_ips = [ scaleway_instance_ip[each.key].id ]
  # private_ips {
  #   address = local.server_private_ip[each.key]
  #}
  #private_network {
  #  pn_id = scaleway_vpc_private_network.priv_net[each.value.network].id
  #}

  additional_volume_ids = [
    for idx, vol in each.value.volumes:
      scaleway_block_volume.volumes[vol.name].id
  ]

  root_volume {
    # The local storage of a DEV1-L instance is 80 GB, subtract 30 GB from the additional l_ssd volume, then the root volume needs to be 50 GB.
    # volume_id = scaleway_instance_volume.data.id
    size_in_gb  = 20
    volume_type = "l_ssd"
  }

  user_data = {
    cloud-init = <<EOF
#cloud-config
ssh_pwauth: false # disable password authentication
disable_root: true # disable root login
hostname: ${each.value.hostname}
fqdn: "${each.value.hostname}.${var.host_domain}"
prefer_fqdn_over_hostname: true
ssh_authorized_keys:%{for name, ssh_public_key in local.ssh_authorized_keys}
- ${ssh_public_key}
%{endfor}

EOF
  }

  security_group_id = scaleway_instance_security_group.sg_server[each.key].id
}

resource "scaleway_instance_private_nic" "private_nic" {
  for_each = var.servers
  private_network_id = scaleway_vpc_private_network.priv_net[each.value.network].id
  server_id = scaleway_instance_server.server[each.key].id
  ipam_ip_ids = [ scaleway_ipam_ip.private_ip[each.key].id ]
}

