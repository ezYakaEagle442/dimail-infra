

def list_ignoreip(groups, hostvars):
    ignoreip_list = []
    oxs = groups['ox']
    for ox in oxs:
        ignoreip_list.append(hostvars[ox]['tech_fqdn'])  

    webfronts = groups['webfront']
    for webfront in webfronts:
        if not 'kube_apps' in hostvars[webfront]:
            continue
        for kube_app_name, kube_app  in hostvars[webfront]['kube_apps'].items():
#           if 'internal' == kube_app['access']:
#               kube_node = kube_app['kube']
#               ignoreip_list.append(hostvars[kube_node]['priv_fqdn'])
            if 'external' == kube_app['access']:
                for cidr in kube_app['source_cidrs']:
                    ignoreip_list.append(cidr)

    if 'kube' in groups and 'kube_worker' in groups:
        for host in groups['kube'] + groups['kube_worker']:
            ignoreip_list.append(hostvars[host]['priv_fqdn'])

    return sorted(set(ignoreip_list))
