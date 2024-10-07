from .compute_mail_domain_filters import FilterModule as compute_mail_domain_filters

def rsync_allows_from_client_domains(client_domains, platforms, env_name, hostname):
    rsync_allows = []
    for client_domain in client_domains:
        proxy_client_domain = compute_mail_domain_filters().compute_proxy(client_domain, platforms, env_name)
        if 'proxy_from' in proxy_client_domain and proxy_client_domain['proxy_from'] == env_name:
            rsync_from = hostname + '.' + platforms[proxy_client_domain['platform']]['host_domain']['name']
            rsync_allows.append(rsync_from)
    return list(set(rsync_allows))
