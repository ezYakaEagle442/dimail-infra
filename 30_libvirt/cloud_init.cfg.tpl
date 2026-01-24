hostname: ${hostname}
fqdn: ${fqdn}
manage_etc_hosts: true
users:%{for name, ssh_public_key in ssh_authorized_keys}
  - name: ${name}
    sudo: ALL=(ALL) NOPASSWD:ALL
    groups: users, admin
    home: /home/${name}
    shell: /bin/bash
    lock_passwd: false
    ssh-authorized-keys:
      - ${ssh_public_key}%{endfor}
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
final_message: "The system is finall up, after $UPTIME seconds"
