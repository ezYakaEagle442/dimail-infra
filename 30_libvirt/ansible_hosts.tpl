mecol:
  hosts:
%{ for host, address in addresses ~}
    ${host}:
      ansible_ssh_host: ${address} 
      private_ip: ${address}
      public_ip: ${address}
      hostname: ${host}
      tech_fqdn: ${host}.libvirt.example.com
      priv_fqdn: ${host}.priv.libvirt.example.com
      network_prefix: ${network_prefix}
%{ endfor ~}
libvirt:
  hosts:
%{ for host in domains ~}
    ${host}:   
%{ endfor ~}
%{ for role, hosts in hosts_for_role ~}
${role}:
  hosts:
%{ for host in hosts ~}
    ${host}:
%{ endfor ~}
%{ endfor }
