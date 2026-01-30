#cloud-config
hostname: ${name}
fqdn: ${name}.${host_domain}
manage_etc_hosts: true
# Create admin group before users so they get added to it
groups:
  - admins
users:%{ for user in sort(keys(ssh_authorized_keys)) }
  - name: ${user}
    groups: users, admins
    appeded: true
    home: /home/${user}
    shell: /bin/bash
    lock_passwd: false
    ssh_authorized_keys:%{ for ssh_key in ssh_authorized_keys[user] }
      - ${ssh_key}%{ endfor ~}
%{ endfor }
ssh_pwauth: false
disable_root: true
write_files:
  - path: /etc/sudoers.d/admins
    permissions: '0440'
    content: |
      %admins ALL=(ALL) NOPASSWD:ALL
