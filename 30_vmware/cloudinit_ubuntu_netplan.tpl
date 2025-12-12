#cloud-config

# https://cloudinit.readthedocs.io/en/latest/reference/modules.html#update-hostname
fqdn: ${fqdn}
hostname: ${hostname}
prefer_fqdn_over_hostname: true
create_hostname_file: true

# https://cloudinit.readthedocs.io/en/latest/reference/modules.html#users-and-groups
users:
  - name: ${admin_user}
    plain_text_passwd: ${admin_pass}
    lock_passwd: false
  - name: ansible
    ssh_authorized_keys:
${ssh_keys}
    plain_text_passwd: ${ansible_pass}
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
              addresses: [${ip_v4}]
              gateway4: ${gateway}
              nameservers:
                addresses : [${dns}]
                search: [${fqdn}]
            ens224:
              link-local: []
              optional: true
              addresses: [${private_ip_1_v4}]
              gateway4: ${gateway_private_1}
            ens256:
              link-local: []
              optional: true
              addresses: [${private_ip_2_v4}]
              gateway4: ${gateway_private_2}
        EOF

        cat > /etc/hosts <<EOF
        127.0.0.1 localhost
        127.0.1.1 ${fqdn} ${hostname}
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
