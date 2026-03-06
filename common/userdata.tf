# In order to use this common file, you need to declare local.userdata on your side.
# Minimal standard usage would be:
# local {
#   userdata = local.common_userdata
# }

locals {
  # yaml encoded userdata, should be used in the server definition
  # don't forget to plug local.userdata in your implementation
  cloudinit_userdata = { for name, server in var.servers:
    name => <<-EOT
      #cloud-config
      ${yamlencode(local.userdata[name])}
    EOT
  }

  # userdata is left as local value to allow each implementation to add whatever is needed
  common_userdata = { for name, server in var.servers:
    name => merge({
      hostname = name
      fqdn = "${ name }.${ var.host_domain }"
      manage_etc_hosts = true
      groups = [ "admins" ]
      users = [ for username in sort(keys(local.ssh_authorized_keys)): {
        name = username
        groups = [ "users" ]
        home = "/home/${ username }"
        shell = "/bin/bash"
        lock_passwd = false
        ssh_authorized_keys = [ for ssh_key in local.ssh_authorized_keys[username]: ssh_key ]
      }]
      ssh_pwauth = false
      disable_root = true
      write_files = flatten([{
        path = "/etc/sudoers.d/admins"
        permissions = "0440"
        content = "%admins ALL=(ALL) NOPASSWD:ALL"
      }, local.wireguard_static_files[name]])
      runcmd = flatten([[
        for username in sort(keys(local.ssh_authorized_keys)):
	        "usermod -aG admins ${username}"
      ], local.wireguard_cmds[name]])
    }, contains(keys(local.wireguard_servers), name) ? {
      packages = ["wireguard"]
    } : {})
  }

  wireguard_cmds = {
    for name, server in var.servers:
      name => contains(server.roles, "wireguard") ? flatten([
        "wg genkey | tee /etc/wireguard/private.key | wg pubkey > /etc/wireguard/public.key",
        "chmod 600 /etc/wireguard/private.key",
        "chmod +x /etc/rc.local",
        "/etc/rc.local",
        "systemctl enable wg-quick@wg0",
        "systemctl start wg-quick@wg0",
        "wg set wg0 private-key /etc/wireguard/private.key",
        [ for user, detail in var.wireguard.users:
          "wg set wg0 peer ${detail.public_key} allowed-ips ${detail.allowed_ips}"
        ],
        "wg-quick save wg0",
      ]) : []
  }

  wireguard_servers = merge([
    for name, server in var.servers:
    contains(server.roles, "wireguard") ? {"${name}": server}  : {}
  ]...)

  bastion_names = flatten([
    for name, server in var.servers:
    contains(server.roles, "bastion") ? [name] : []
  ])

  bastion_priv_fqdns = [ for bastion_name in local.bastion_names: "${bastion_name}.priv.${var.host_domain}" ]
  bastion_public_fqdns = [ for bastion_name in local.bastion_names: "${bastion_name}.${var.host_domain}" ]

  wireguard_static_files = {
    for name, server in var.servers:
      name => contains(server.roles, "wireguard") ? [{
        content = file("${path.module}/../common/wireguard/pubkey-server.py")
        path = "/opt/pubkey-server.py"
        owner = "root:root"
        permissions = "0600"
      }, {
        content = "Password ${random_password.wg_api_password[name].result}"
        path = "/opt/pubkey-password"
        owner = "root:root"
        permissions = "0600"
      }, {
        content = templatefile("${path.module}/../common/wireguard/wg0.conf.tftpl", {
          bastion_names = [for name in local.bastion_names: "${name}.priv.${var.host_domain}"],
          wg_subnet = var.wireguard.subnet,
          wg_server = server.wg_address
        })
        path = "/etc/wireguard/wg0.conf"
        owner = "root:root"
        permissions = "0600"
      }, {
        content = file("${path.module}/../common/wireguard/rc.local")
        path = "/etc/rc.local"
        owner = "root:root"
        permissions = "0600"
      }] : []
  }

  wireguard_links = var.wireguard.users != null ? merge([ for user_name, user in var.wireguard.users: 
    { for server_name, server in local.wireguard_servers: 
      "${server_name}_${user_name}" => {
         "server" = server,
         "user" = user,
         "server_name" = server_name,
         "user_name" = user_name,
      }
    }
  ]...) : {}
}

resource "random_password" "wg_api_password" {
  for_each = local.wireguard_servers
  length   = 32
}

data "http" "wireguard_public_key" {
  for_each = local.wireguard_servers

  url = "http://${local.server_public_ip[each.key]}:3615"

  request_headers = {
    Authorization = "Password ${random_password.wg_api_password[each.key].result}"
  }

  retry {
    attempts     = 20
    min_delay_ms = 5000
    max_delay_ms = 5000
  }
}

resource "local_file" "ssh_config" {
  for_each = fileset("${var.config_path}/assets/ssh_keys", "*")
  filename = "../outputs/ssh_config_${var.env.name}_${each.value}"
  content  = templatefile("${path.module}/../common/templates/ssh_config.tftpl", {
    host_domain = var.host_domain
    skip_jumphost_for_bastion = length(keys(local.wireguard_servers)) > 0
    bastion_priv_fqdn = local.bastion_priv_fqdns[0]
    jumphost = length(keys(local.wireguard_servers)) > 0 ? local.bastion_priv_fqdns[0] : local.bastion_public_fqdns[0]
    username = each.value
  })
}


resource "local_file" "wireguard_config" {
  for_each = local.wireguard_links
  filename = "../outputs/${var.env.name}_${each.key}.conf"
  content  = templatefile("${path.module}/../common/templates/wireguard_peer_config.tftpl", {
    server_key = data.http.wireguard_public_key[each.value.server_name].body
    client_ip = each.value.user.allowed_ips
    allowed_ips = "${var.wireguard.subnet},${join(",", [for name, network in var.networks: network.ip_range])}"
    wireguard_hostname = "${each.value.server_name}.${var.host_domain}"
    env_name = var.env.name
  })
}


# output "wireguard_config_for_clients" {
#  value = { for user,net in var.wireguard.user: 
#            user => templatefile("${path.module}/../common/templates/wireguard_client.tftpl", {})
#  }
#}
