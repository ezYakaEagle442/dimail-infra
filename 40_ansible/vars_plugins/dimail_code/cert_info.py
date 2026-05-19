def cert_info_tech_domain(tech_domain, groups, hostvars):
    #if '__dimail_check' not in tech_domain:
    #    raise AnsibleFilterError("error: tech_domain has not been filtered with dimail_check_tech_domain")
    subdomains = []
    if 'imap_front' in groups:
        subdomains.append('imap')
    if 'smtp' in groups:
        subdomains.append('smtp')
        subdomains.append('mx')
    if 'webfront' in groups:
        subdomains.append('soap')
    if 'idp' in groups and 'webfront' in groups:
        subdomains.append('auth')
        

    oidc = False

    for hostvar in hostvars.values():
        if 'ox_params' in hostvar:
            if 'oidc' in hostvar['ox_params']:
                oidc = True
    if oidc:
        subdomains.append('oidc')

    # Il n'y a pas de certificat SSL sur webmail.<tech_domain>
    #if 'ox' in groups:
    #    subdomains.append('webmail')
    return {
        'domains': [subdomain + '.' + tech_domain['name']
                    for subdomain in subdomains],
        'domain': tech_domain['name'],
        'cert_name': tech_domain['cert_name'],
    }

def cert_info_host(hostvar):
    return {
        'domains': [hostvar['hostname'] + '.' + hostvar['host_domain']['name']],
        'domain': hostvar['host_domain']['name'],
        'cert_name': 'tech_' + hostvar['hostname'],
    }

def cert_info_app(app, host_domain):
    domain = f"{app}.{host_domain['name']}"
    return {
            'domains': [domain],
            'domain': domain,
            'cert_name': 'webfront_' + app,
    }

def cert_info_domain(mail_domain):
    domains = []
    if 'webmail_domain' in mail_domain:
        domains.append(mail_domain['webmail_domain'])

    for prop in [ 'imap_domain', 'smtp_domain' ]:
        domains.append(mail_domain[prop])

    domains = sorted(set(domains))

    return {
        'domain': mail_domain['name'],
        'cert_name': mail_domain['cert_name'],
        'domains': domains,
    }

def cert_info(groups, hostvars):
    certs = []
    anyhost = groups['mecol'][0]
    tech_domain = hostvars[anyhost]['tech_domain']
    host_domain = hostvars[anyhost]['host_domain']
    client_domains = hostvars[anyhost]['mail_domains']
    webfront = groups['webfront'][0]

    # tech domain
    certs.append(cert_info_tech_domain(tech_domain, groups, hostvars))

    # client domains
    for client_domain in client_domains:
        certs.append(cert_info_domain(client_domain))

    # host certs
    for host in groups['cert_manager'] + groups['cert_user']:
        if hostvars[host]['is_public']:
            certs.append(cert_info_host(hostvars[host]))

    # api domain
    certs.append(cert_info_app('api', host_domain))

    if hostvars[anyhost]['features']['use_dimail_oidc']:
        domain = hostvars[anyhost]['dimail_oidc']['domain_name']
        default_domain = f"messagerie.{host_domain['name']}"
        domains = [ domain ]
        if default_domain != domain:
            domains.append(default_domain)
        certs.append({
            'domain': domain,
            'cert_name': 'webfront_messagerie',
            'domains': domains,
        })

    if 'kubectl' in groups and len(groups['kubectl']) > 0:
        for kubectl in groups['kubectl']:
            for kube in hostvars[kubectl]['kubes']:
                for kube_app in hostvars[kube]['kube_app_names']:
                    app = hostvars[kube]["kube_apps"][kube_app]["app"]
                    certs.append(cert_info_app(f"{kube_app}.{app}", host_domain))
    return certs
