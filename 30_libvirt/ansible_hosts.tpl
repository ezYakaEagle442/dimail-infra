mecol:
  hosts:
%{ for server, address in addresses ~}
    ${server}:
      ansible_ssh_host: ${server}.libvirt.example.com 
      private_ip: ${address}
      public_ip: ${address}
      hostname: ${server}
      tech_fqdn: ${server}.libvirt.example.com
      priv_fqdn: ${server}.priv.libvirt.example.com
%{ endfor ~}
libvirt:
  hosts:
%{ for server in domains ~}
    ${server}:   
%{ endfor ~}
%{ for role, servers in servers_for_role ~}
${role}:
  hosts:
%{ for server in servers ~}
    ${server}:
%{ endfor ~}
%{ endfor }
