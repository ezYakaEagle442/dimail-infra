version: 2
ethernets:
  ens3:
    addresses: ['${cidr}']
    gateway4: '${network_prefix}.1'
    dhcp4: no
    nameservers:
      addresses:
        - 8.8.8.8
        - 8.8.4.4
