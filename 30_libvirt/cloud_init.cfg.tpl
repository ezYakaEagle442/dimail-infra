hostname: ${ hostname }
fqdn: ${ fqdn }
manage_etc_hosts: true
users:
%{ for name in sort(keys(jsondecode(ssh_authorized_keys))) ~}
  - name: ${ name }
    groups: users, sudo
    home: /home/${ name }
    shell: /bin/bash
    lock_passwd: true
    ssh-authorized-keys:
    %{ for key in jsondecode(ssh_authorized_keys)[name] ~}
      - ${ key }
    %{ endfor ~}
%{ endfor ~}
ssh_pwauth: true
disable_root: false
chpasswd:
  expire: false
  users:
  - name: debian
    password: password
    type: text
packages:
    - qemu-guest-agent
    - python3
runcmd:
    - [ sh, -c, 'echo $(date) | sudo tee -a /root/runcmd.log' ]
final_message: "The system is finally up, after $UPTIME seconds"
