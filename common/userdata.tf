locals {
  cloudinit_userdata = { for name, server in var.servers:
    name => <<-EOT
      #cloud-config
      hostname: ${ name }
      fqdn: ${ name }.${ var.host_domain }
      manage_etc_hosts: true
      users:%{ for name in sort(keys(local.ssh_authorized_keys)) }
        - name: ${ name }
          groups: users, admins
          home: /home/${ name }
          shell: /bin/bash
          lock_passwd: false
          ssh_authorized_keys:%{ for ssh_key in local.ssh_authorized_keys[name] }
            - ${ ssh_key }%{ endfor ~}
      %{ endfor }
      ssh_pwauth: false
      disable_root: true
      write_files:
        - path: /etc/sudoers.d/admins
          permissions: '0440'
          content: |
            %admins ALL=(ALL) NOPASSWD:ALL
      EOT
  }
}
