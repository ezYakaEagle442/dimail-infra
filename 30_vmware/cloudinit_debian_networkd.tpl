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

        # Overwrite /etc/resolv.conf with the correct DNS servers (dns_list is JSON array)
        echo "" > /etc/resolv.conf
        if command -v jq >/dev/null 2>&1; then
          for dns_server in $$(printf '%s' '${dns_list}' | jq -r '.[]'); do
            if [ -n "$$dns_server" ]; then
              echo "nameserver $$dns_server" >> /etc/resolv.conf
            fi
          done
        else
          for dns_server in $$(printf '%s' '${dns_list}' | tr -d '[]"' | tr ',' ' '); do
            if [ -n "$$dns_server" ]; then
              echo "nameserver $$dns_server" >> /etc/resolv.conf
            fi
          done
        fi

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
        # Read mounts in order and find unpartitioned disks, then format and mount them.
        # Guard mkfs with blkid: re-runs of cloud-init must not reformat existing data.
        mounts=$$(echo '${local_volumes}' | jq -r '.[].mount')
        disks=( $$(lsblk -ndo NAME,TYPE,MOUNTPOINT | awk '$$2=="disk" && $$3=="" {print "/dev/"$$1}') )
        i=0
        for m in $$mounts; do
          dev=$${disks[$$i]}
          if [ -b "$$dev" ]; then
            if ! blkid "$$dev" >/dev/null 2>&1; then
              mkfs.ext4 -F "$$dev"
            fi
            mkdir -p "$$m"
            entry="$$dev $$m ext4 defaults 0 2"
            grep -Fqx "$$entry" /etc/fstab || echo "$$entry" >> /etc/fstab
            mount "$$m" 2>/dev/null || true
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
  # Reboot once on first cloud-init run, then never again. If cloud-init
  # re-executes (clean+init) on a system that already provisioned, the
  # sentinel skips the reboot to prevent a boot loop.
  - /usr/bin/bash -c '[ -f /var/lib/dimail-bootstrap-done ] && exit 0; touch /var/lib/dimail-bootstrap-done; /usr/sbin/reboot'
