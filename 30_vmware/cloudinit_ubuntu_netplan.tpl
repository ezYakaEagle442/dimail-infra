#cloud-config
ssh_pwauth: false # disable password authentication
disable_root: true # disable root login
hostname: "${hostname}"
fqdn: "${fqdn}"
prefer_fqdn_over_hostname: true
ssh_authorized_keys:%{for name, ssh_public_key in jsondecode(ssh_authorized_keys)}
   - ${ssh_public_key}
%{endfor}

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

%{ if length(jsondecode(local_volumes)) > 0 }
  - path: /tmp/setup-disks.sh
    content: |
        #!/bin/bash
        set -e
        if ! command -v jq >/dev/null 2>&1; then
          apt-get update -y
          apt-get install -y -q jq e2fsprogs
        fi
        mounts=$$(echo '${local_volumes}' | jq -r '.[].mount')
        disks=( $$(lsblk -ndo NAME,TYPE,MOUNTPOINT | awk '$$2=="disk" && $$3=="" {print "/dev/"$$1}') )
        i=0
        for m in $$mounts; do
          dev=$${disks[$$i]}
          if [ -b "$$dev" ]; then
            mkfs.ext4 -F "$$dev"
            mkdir -p "$$m"
            echo "$$dev $$m ext4 defaults 0 2" >> /etc/fstab
            mount "$$m"
            i=$$((i+1))
          fi
        done
%{ endif }

runcmd:
  - /usr/bin/sed -i 's/XKBLAYOUT="us"/XKBLAYOUT="fr"/' /etc/default/keyboard
  - /usr/bin/bash /tmp/manual-network.sh
  - /usr/bin/bash -c 'echo "blacklist floppy" > /etc/modprobe.d/blacklist-floppy.conf'
  - /usr/sbin/dpkg-reconfigure initramfs-tools
  - /usr/bin/apt-get update -y
  - /usr/bin/apt-get dist-upgrade -y
  - /usr/sbin/reboot
