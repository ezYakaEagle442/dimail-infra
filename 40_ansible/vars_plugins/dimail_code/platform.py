def all_platform_ips(groups, hostvars):
    ips = []
    for host in groups['mecol']:
        ips.append(hostvars[host]['private_ip'])
        if 'public_ip' in hostvars[host]:
             public_ip = hostvars[host]['public_ip'] 
             if public_ip != '':
                 ips.append(public_ip)
    return ips
