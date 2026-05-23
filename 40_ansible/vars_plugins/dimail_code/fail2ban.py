from ansible.utils.display import Display

display = Display()

def _hosts_in_group(group, groups, hostvars):
    ips = []
    # Le groupe n'existe pas
    if not group in groups:
        return ips
    # Le groupe existe
    for srv in groups[group]:
        ips.append(hostvars[srv]['priv_fqdn'])
        if 'public_ip' in hostvars[srv]:
            ips.append(hostvars[srv]['public_ip'])
    return ips

def _hosts_for_kubeapp(app, groups, hostvars):
    ips = []
    for srv in groups['kube']:
        if not 'kube_apps' in hostvars[srv]:
            continue
        for kube_app_name, kube_app in hostvars[srv]['kube_apps'].items():
            if not kube_app['app'] == app:
                continue
            if 'internal' == kube_app['access']:
                control_plane = kube_app['kube']
                ips.append(hostvars[control_plane]['priv_fqdn'])
                if 'public_ip' in hostvars[srv]:
                    ips.append(hostvars[srv]['public_ip'])
                for srv in groups['kube_worker']:
                    if hostvars[srv]['control_plane'] == control_plane:
                        ips.append(hostvars[srv]['priv_fqdn'])
                        if 'public_ip' in hostvars[srv]:
                            ips.append(hostvars[srv]['public_ip'])
            if 'external' == kube_app['access']:
                for cidr in kube_app['source_cidrs']:
                    ips.append(cidr)

    return ips


def fail2ban_config(hostname, groups, hostvars):
    ignore_ip = {}

    ###
    ### La jail 'sshd'
    ### 

    # La jail 'sshd' concerne toutes les machines
    sshd_ips = []
    # Si hostname a le role 'bastion'...
    if hostname in groups['bastion']:
        # Si on utilise wireguard, il ne faut pas ban les serveurs wireguard
        sshd_ips = _hosts_in_group('wireguard', groups, hostvars)
    # Et de toutes façons...
    # - il ne faut pas ban api_server
    # - il ne faut pas ban bastion
    ignore_ip['sshd'] = (
        sshd_ips + 
        _hosts_in_group('api_server', groups, hostvars) +
        _hosts_in_group('bastion', groups, hostvars)
    )

    ###
    ### La jail 'postfix'
    ###

    # Si hostname a le role SMTP
    smtp_ips = []
    if hostname in groups['smtp']:
        # Il ne faut pas ban les serveurs OX
        # Il ne faut pas ban les serveurs KUBE des appli 'ox8' et 'ox8-oidc'
        smtp_ips = (
            _hosts_in_group('ox', groups, hostvars) + 
            _hosts_in_group('kube', groups, hostvars) +
            _hosts_in_group('kube_worker', groups, hostvars) +
            _hosts_for_kubeapp('ox8', groups, hostvars) + 
            _hosts_for_kubeapp('ox8-oidc', groups, hostvars)
        )

    # Si hostname a le role MX
    mx_ips = []
    if hostname in groups['mx']:
        # Faut il protéger quelqu'un ?
        pass

    # La jail 'postfix' concerne les serveurs MX et SMTP
    if hostname in groups['smtp'] or hostname in groups['mx']:
        ignore_ip['postfix'] = smtp_ips + mx_ips

    ###
    ### La jail 'dovecot-pop3imap'
    ### 

    # Si hostname est un serveur IMAP_FRONT
    front_ips = []
    if hostname in groups['imap_front']:
        # Il ne faut pas ban les serveurs OK
        # Il ne faut pas ban les serveurs KUBE des appli 'ox8' et 'ox8-oidc'
        front_ips = (
            _hosts_in_group('ox', groups, hostvars) +
            _hosts_for_kubeapp('ox8', groups, hostvars) +
            _hosts_for_kubeapp('ox8-oidc', groups, hostvars)
        )
    display.v(f"front_ips are: {front_ips}")

    # Si hostname est un serveur IMAP_STORE
    store_ips = []
    if hostname in groups['imap_store']:
        # Il ne faut pas ban les serveurs imap_front
        store_ips = _hosts_in_group('imap_front', groups, hostvars)

    # La jail 'dovecot-pop3imap' concerne les servers IMAP_FRONT et IMAP_STORE
    if hostname in groups['imap_front'] or hostname in groups['imap_store']:
        ignore_ip['dovecot-pop3imap'] = front_ips + store_ips

    ###
    ### Unique
    ###

    # On dédoublonne et on met dans l'ordre alphabétique
    for jail in ignore_ip.keys():
        ignore_ip[jail] = sorted(set(ignore_ip[jail]))

    display.v(f"ignore_ip is {ignore_ip}")

    return ignore_ip

def list_ignoreip(groups, hostvars):
    raise Exception('Deprecated')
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
