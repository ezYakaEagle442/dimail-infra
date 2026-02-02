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
    name => {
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
      write_files = [{
        path = "/etc/sudoers.d/admins"
        permissions = "0440"
        content = "%admins ALL=(ALL) NOPASSWD:ALL"
      }]
      runcmd = [ for username in sort(keys(local.ssh_authorized_keys)): 
	"usermod -aG admins ${username}"
      ]
    }
  }
}
