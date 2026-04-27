write_files:
  - path: /tmp/manual-network.sh
    content: |
        #!/bin/bash

        cat > /etc/netplan/1-netcfg.yaml <<EOF
        network:
          version: 2
          renderer: networkd
          ethernets:
%{ if ip_v4 != "" }
            ens192:
              link-local: []
              optional: true
              addresses: [${ip_v4}]
              gateway4: ${gateway}
              nameservers:
                addresses:
%{ for s in jsondecode(dns_list) }
                  - ${s}
%{ endfor }
                search: [${host_domain}]
%{ else }
            ens192:
              dhcp4: true
%{ endif }
%{ if private_ip_1_v4 != "" }
            ens224:
              link-local: []
              optional: true
              addresses: [${private_ip_1_v4}]
              gateway4: ${gateway_private_1}
%{ else }
            ens224:
              dhcp4: true
%{ endif }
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
  - /usr/bin/sed -i 's/XKBLAYOUT="us"/XKBLAYOUT="fr"/' /etc/default/keyboard
  - /usr/bin/bash /tmp/manual-network.sh
  - /usr/bin/bash -c 'echo "blacklist floppy" > /etc/modprobe.d/blacklist-floppy.conf'
  - /usr/sbin/dpkg-reconfigure initramfs-tools
  - /usr/bin/apt-get update -y
  - /usr/bin/apt-get dist-upgrade -y
%{ if length(jsondecode(local_volumes)) > 0 }
  - /bin/bash /tmp/setup-disks.sh
%{ endif }
  # Reboot once on first run; sentinel prevents loops if cloud-init re-executes.
  - /usr/bin/bash -c '[ -f /var/lib/dimail-bootstrap-done ] && exit 0; touch /var/lib/dimail-bootstrap-done; /usr/sbin/reboot'
