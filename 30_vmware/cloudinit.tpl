#cloud-config

# https://cloudinit.readthedocs.io/en/latest/reference/modules.html#update-hostname
fqdn: ${hostname}.centralesupelec.fr
hostname: ${hostname}
prefer_fqdn_over_hostname: true
create_hostname_file: true

# https://cloudinit.readthedocs.io/en/latest/reference/modules.html#users-and-groups
users:
  - name: root
    plain_text_passwd: aqwzsxedcrfv
    lock_passwd: false
  - name: ansible
    ssh_authorized_keys:
     - ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQCY3tklelKe0dk0isKHTllsEvRnseGTpKcFIZ74DUI4pef1czpWlSnwl1gXAagtL3D2tvT/OLDVd5yFY4tdywAzgAFS44PtxQZNa1JfLmkXNsqdNCBadFZtdgDxpA/lKWiAwJk+2YHqhgtTIyh1Zv0y0z1bu6FI7SmMFAmuacl/Mq8Cm7Tf4+bZ6H3g0sKDpaCuVo4+ew0Fd9cjQwD8COiWgJUsceQV5iNP49xC64E9/8qHGpdAM/2M7IGytLMav+R7h9Q7JP9vdFcJy6L6yAu++TJuHv/b1jTLsVaY2qQOPIHkb+P/Ejg+tL3O9Vm1pEWUIMe0ZqWDQ7CkE+Rgc+o/ ecp\bedreags@SPDE5500344
    plain_text_passwd: aqwzsxedcrfv
    lock_passwd: false
    sudo: ['ALL=(ALL) NOPASSWD:ALL']
    groups: sudo
    shell: /bin/bash

# XXX Workaround for https://bugs.launchpad.net/cloud-images/+bug/2018225
# We should use network-config vApp instead, once available
write_files:
  - path: /tmp/manual-network.sh
    content: |
        #!/bin/bash

        cat > /etc/netplan/1-netcfg.yaml <<EOF
        network:
          version: 2
          renderer: networkd
          ethernets:
            ens192:
              link-local: []
              optional: true
              addresses: [${ip}]
              gateway4: ${gateway}
              nameservers:
                addresses : [${dns}]
                search: [centralesupelec.fr]
            ens224:
              link-local: []
              optional: true
              addresses: [${private_ip_1}]
              gateway4: ${gateway_private_1}
            ens256:
              link-local: []
              optional: true
              addresses: [${private_ip_2}]
              gateway4: ${gateway_private_2}
        EOF

        cat > /etc/hosts <<EOF
        127.0.0.1 localhost
        127.0.1.1 ${hostname}.centralesupelec.fr ${hostname}
        EOF

        sudo netplan apply

runcmd:
  - /usr/bin/sed -i 's/XKBLAYOUT="us"/XKBLAYOUT="fr"/' /etc/default/keyboard
  - /usr/bin/bash /tmp/manual-network.sh
  - /usr/bin/bash -c 'echo "blacklist floppy" > /etc/modprobe.d/blacklist-floppy.conf'
  - /usr/sbin/dpkg-reconfigure initramfs-tools
  - /usr/bin/apt-get update -y
  - /usr/bin/apt-get dist-upgrade -y
  - /usr/sbin/reboot
