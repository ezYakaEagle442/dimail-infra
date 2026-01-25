hostname: ${ hostname }
fqdn: ${ fqdn }
manage_etc_hosts: true
users: 
%{ for name in sort(keys(jsondecode(ssh_authorized_keys))) ~}
  - name: ${ name }
    groups: users, admins
    home: /home/${ name }
    shell: /bin/bash
    lock_passwd: false
    ssh_authorized_keys:
%{ for key in jsondecode(ssh_authorized_keys)[name] ~}
      - ${ key }
%{ endfor ~}
%{ endfor ~}
ssh_pwauth: false
disable_root: true
write_files:
  - path: /etc/sudoers.d/admins
    permissions: '0440'
    content: |
      %admins ALL=(ALL) NOPASSWD:ALL
