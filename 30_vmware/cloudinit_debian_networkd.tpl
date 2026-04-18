write_files:
  - path: /tmp/manual-network.sh
    content: |
        #!/bin/bash

        cat > /etc/network/interfaces <<EOF
        auto lo
        iface lo inet loopback

      %{ if ip_v4 != "" }
        auto ens192
        iface ens192 inet static
          address ${ip_v4}
          netmask ${netmask_v4}
          gateway ${gateway}
          dns-nameservers ${dns}
      %{ else }
        auto ens192
        iface ens192 inet dhcp
      %{ endif }

      %{ if private_ip_1_v4 != "" }
        auto ens224
        iface ens224 inet static
          address ${private_ip_1_v4}
          netmask ${private_netmask_1_v4}
          gateway ${gateway_private_1}
      %{ else }
        auto ens224
        iface ens224 inet dhcp
      %{ endif }
        EOF

        cat > /etc/hosts <<EOF
        127.0.0.1 localhost
        127.0.1.1 ${fqdn} ${hostname}
        EOF

        # Overwrite /etc/resolv.conf with the correct DNS servers
        echo "" > /etc/resolv.conf
        for dns_server in $(echo "${dns}" | tr ',' ' '); do
          echo "nameserver $dns_server" >> /etc/resolv.conf
        done

        systemctl restart networking

%{ if length(jsondecode(local_volumes)) > 0 }
  - path: /tmp/setup-disks.sh
    content: |
        #!/bin/bash
        set -e
        if ! command -v jq >/dev/null 2>&1; then
          apt-get update -y
          apt-get install -y -q jq e2fsprogs
        fi
        # Read mounts in order and find unpartitioned disks, then format and mount them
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
  - /usr/bin/bash -c "usermod -aG debian admins"
  - /usr/bin/sed -i 's/XKBLAYOUT="us"/XKBLAYOUT="fr"/' /etc/default/keyboard
  - /usr/bin/bash /tmp/manual-network.sh
  - /usr/bin/bash -c 'echo "blacklist floppy" > /etc/modprobe.d/blacklist-floppy.conf'
  - /usr/sbin/dpkg-reconfigure initramfs-tools
  - /usr/bin/apt-get update -y
  - /usr/bin/apt-get dist-upgrade -y
%{ if length(jsondecode(local_volumes)) > 0 }
  - /bin/bash /tmp/setup-disks.sh
%{ endif }
  - /usr/sbin/reboot
