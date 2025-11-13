def all_platform_ips(groups, hostvars):
    all_ips = []
    for host in groups['mecol']:
        all_ips.append(hostvars[host]['private_ip'])
        if 'public_ip' in hostvars[host]:
             public_ip = hostvars[host]['public_ip'] 
             if public_ip != '':
                 all_ips.append(public_ip)
    ips = list(set(all_ips))
    ips.sort()
    return ips
