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
      }, local.wireguard_python_server[name]])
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
      name => contains(keys(local.wireguard_servers), name) ? flatten([
        "wg genkey | tee /etc/wireguard/private.key | wg pubkey > /etc/wireguard/public.key",
        "chmod 600 /etc/wireguard/private.key",
        "python3 /opt/pubkey-server.py &",
        "ip link add dev wg0 type wireguard",
        "ip address add dev wg0 10.199.0.1/24",
        "wg set wg0 private-key /etc/wireguard/private.key",
        "wg set wg0 listen-port 51820", 
        [ for user, detail in var.wireguard_users: 
          "wg set wg0 peer ${detail.public_key} allowed-ips ${detail.allowed_ips}"
        ],
        "ip link set up dev wg0",
        "echo 1 > /proc/sys/net/ipv4/ip_forward",
        "iptables -t nat -A POSTROUTING -s 10.199.0.0/24 -p tcp --dport 22 -j MASQUERADE",
      ]) : []
  }

  wireguard_python_server = {
    for name, server in var.servers:
      name => contains(keys(local.wireguard_servers), name) ? [{
        content = file("../common/pubkey-server.py")
        path = "/opt/pubkey-server.py"
        owner = "root:root"
        permissions = "0600"
      }, {
        content = "Password ${random_password.wg_api_password[name].result}"
        path = "/opt/pubkey-password"
        owner = "root:root"
        permissions = "0600"
      }] : []
  }

  wireguard_servers = merge([
    for name, server in var.servers: 
    contains(server.roles, "wireguard") ? {"${name}": server}  : {}
  ]...)

}

resource "random_password" "wg_api_password" {
  for_each = local.wireguard_servers
  length   = 32
}

data "http" "wireguard_public_key" {
  for_each = local.wireguard_servers

  url = "http://${local.server_public_ip[each.key]}:8080"

  request_headers = {
    Authorization = "Password ${random_password.wg_api_password[each.key].result}"
  }

  retry {
    attempts     = 20
    min_delay_ms = 5000
    max_delay_ms = 5000
  }
}
