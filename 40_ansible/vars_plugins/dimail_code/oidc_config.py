def all_kube_apps(groups, hostvars) -> dict:
    kube_apps = {}
    for host in groups['kube']:
        for name, app in hostvars[host]['kube_apps'].items():
            kube_apps[name] = app
    return kube_apps

def filter_kube_apps(groups, hostvars, key, vals) -> dict:
    kube_apps = all_kube_apps(groups, hostvars)
    res = {}
    for name, app in kube_apps.items():
        if key not in app:
            continue
        if app[key] not in vals:
            continue
        res[name] = app
    return res

import ansible.utils.display
def ox8_kube_apps(groups, hostvars) -> dict:
    display  = ansible.utils.display.Display()
    display.display(f"Type de hostvars: {type(hostvars)}")
    return filter_kube_apps(groups, hostvars, "app", [ "ox8", "ox8-oidc" ])

# Essai d'injection en dur d'une variable... Marche pas pour le moment.
# Le but : injecter hostvars au marteau.
def cochon(host, hostvars):
    display  = ansible.utils.display.Display()
    display.display(f"Je fais le cochon pour {host}")
    hostvars._variable_manager._inventory.get_host(host).set_variable("cochonvars", "coincoin")
    return "Céfé"

### import ansible.inventory
### import ansible.utils.display
### def ox8_kube_apps(entities, groups) -> dict:
###     display  = ansible.utils.display.Display()
###     display.display("Analyse...")
###     for entity in entities:
###         if isinstance(entity, ansible.inventory.group.Group):
###             display.display(f"Le groupe {entity.name}")
###         elif isinstance(entity, ansible.inventory.host.Host):
###             display.display(f"Le host {entity.name}")
###             v = entity.get_magic_vars()
###             display.display(f"Les vars: {v} type = {type(v)}")
###         else:
###             display.display(f"** Pour {entity}: {entity.name}")
###             t = type(entity)
###             print(f"Mon type: {t}")
###             d = entity.__dict__
###             for k in d.keys():
###                 print(f"J'ai {k}")
###             d = t.__dict__
###             for k in d.keys():
###                 print(f"Mon type a {k}")
###     return xxox8_kube_apps(groups, {})
### 
def internal_kube_apps(groups, hostvars) -> dict:
    return filter_kube_apps(groups, hostvars, "access", [ "internal" ])

def have_ox_oidc_server(groups, hostvars) -> bool:
    for host in groups['kube']:
        for name, app in hostvars[host]['kube_apps'].items():
            if app['app'] == "ox8-oidc":
                return True
    if 'ox' not in groups:
        raise Exception("The is no OX server, but you activated OIDC. Too weird for me.")
    for ox in groups['ox']:
        if 'ox_params' not in hostvars[ox]:
            raise Exception(f"There is an OX server, {ox}, which does not have an 'ox_params'. Can't handle that.")
        if 'oidc' in hostvars[ox]['ox_params']:
            return True
    
    return False

def kube_oidc_config(groups, hostvars):
    if not 'webfront' in groups:
        raise Exception("Je ne peux pas travailler sans webfront")
    if len(groups['webfront']) == 0:
        raise Exception("Je ne peux pas travailler sans webfront")

    kube_oidc_apps = filter_kube_apps(groups, hostvars, "app", [ "ox8-oidc" ])

    webfront = groups['webfront'][0]
    wf_hostvars = hostvars[webfront]
    use_dimail = wf_hostvars['features']['use_dimail_oidc']
    use_keycloak = wf_hostvars['features']['use_keycloak_oidc']

    if not use_dimail and not use_keycloak:
        # Il n'y a pas d'OIDC du tout
        return {}
    if use_dimail and use_keycloak:
        raise Exception("The two features 'use_dimail_oidc' and 'use_keycloak_oidc' are exclusive one of the other. Choose.")

    res = {}
    secrets = wf_hostvars['ox8_secrets']

    for name, kube_app in kube_oidc_apps.items():
        if name not in secrets:
            raise Exception(f"Il me manque l'appli {name} dans ox8_secrets")
        if 'client_secret' not in secrets[name]:
            raise Exception(f"Il me manque le client_secret dans l'appli {name} dans ox8_secrets")

        host_domain = wf_hostvars["host_domain"]["name"]
        webmail_domain = f"{ name }.ox8-oidc.{ host_domain }"
        oidc = {}
        if use_keycloak:
            cfg = wf_hostvars['keycloak_oidc']
            oidc = {
                "client_id":       cfg['client_id'],
                "client_secret":   secrets[name]['client_secret'],
                "access_token_lifetime_h": cfg['access_token_lifetime_h'],
                "access_token_lifetime":  cfg['access_token_lifetime_h'] * 3600,
                "refresh_token_lifetime_d": cfg['refresh_token_lifetime_d'],
                "refresh_token_lifetime": cfg['refresh_token_lifetime_d'] * 86400,
                "webmail_domain":  webmail_domain,
                "failure_url":     cfg["failure_url"],
                "url_after_logout":       "https://www.google.com",
                "issuer":                 f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }",
                "authorization_endpoint": f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/auth",
                "token_endpoint":         f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/token",
                "jwks_endpoint":          f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/certs",
                "logout_endpoint":        f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/logout",
                "introspect_endpoint":    f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/token/introspect",
            }

        if use_dimail:
            cfg = wf_hostvars['dimail_oidc']
            issuer = cfg["issuer"]
            base_url = issuer
            if not issuer.endswith('/'):
                base_url += '/'
            oidc = {
                "client_id":       name,
                "client_secret":   secrets[name]['client_secret'],
                "access_token_lifetime_h":  cfg['access_token_lifetime_h'],
                "access_token_lifetime":  cfg['access_token_lifetime_h'] * 3600,
                "refresh_token_lifetime_d":  cfg['refresh_token_lifetime_d'],
                "refresh_token_lifetime":  cfg['refresh_token_lifetime_d'] * 86400,
                "failure_url":     cfg["failure_url"],
                "webmail_domain":  webmail_domain,
                "url_after_logout":       f"{ base_url }",
                "issuer":                 f"{ issuer }",
                "authorization_endpoint": f"{ base_url }authorization",
                "token_endpoint":         f"{ base_url }token",
                "jwks_endpoint":          f"{ base_url }cacapoum",
                "logout_endpoint":        f"{ base_url }endsession",
                "introspect_endpoint":    f"{ base_url }token/introspect",
            }

        res[name] = oidc
    return res

def oidc_config(groups, hostvars):
    anyhost = groups['mecol'][0]
    use_dimail = hostvars[anyhost]['features']['use_dimail_oidc']
    use_keycloak = hostvars[anyhost]['features']['use_keycloak_oidc']
    if use_dimail and use_keycloak:
        raise Exception("The two features 'use_dimail_oidc' and 'use_keycloak_oidc' are exclusive one of the other. Choose.")
    if use_dimail or use_keycloak:
        if not have_ox_oidc_server(groups, hostvars):
            raise Exception("You activated OIDC, but no OX server is using it. How can that work properly ?")

    if not use_dimail and not use_keycloak:
        if have_ox_oidc_server(groups, hostvars):
            raise Exception("You did not activate OIDC, but some OX serve are expecting it. Please fix.")
        return {}

    if use_keycloak:
        cfg = hostvars[anyhost]['keycloak_oidc']
        return {
            "client_id":       cfg["client_id"],
            "client_secret":   cfg["client_secret"],
            "access_token_lifetime_h":  cfg['access_token_lifetime_h'],
            "access_token_lifetime":  cfg['access_token_lifetime'] * 3600,
            "refresh_token_lifetime_d":  cfg['refresh_token_lifetime_d'],
            "refresh_token_lifetime":  cfg['refresh_token_lifetime'] * 86400,
            "webmail_domain":  cfg["webmail_domain"],
            "failure_url":     cfg["failure_url"],
            "url_after_logout":  "https://www.google.fr",
            "issuer":                 f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }",
            "authorization_endpoint": f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/auth",
            "token_endpoint":         f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/token",
            "jwks_endpoint":          f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/certs",
            "logout_endpoint":        f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/logout",
            "introspect_endpoint":    f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/token/introspect",
        }

    if use_dimail:
        cfg = hostvars[anyhost]['dimail_oidc']
        issuer = cfg["issuer"]
        base_url = issuer
        if not issuer.endswith('/'):
            base_url += '/'
        return {
            "client_id":       cfg['ox7_client_id'],
            "client_secret":   cfg['ox7_client_secret'],
            "access_token_lifetime_h":  cfg['access_token_lifetime_h'],
            "access_token_lifetime":  cfg['access_token_lifetime_h'] * 3600,
            "refresh_token_lifetime_d":  cfg['refresh_token_lifetime_d'],
            "refresh_token_lifetime":  cfg['refresh_token_lifetime_d'] * 86400,
            "failure_url":     cfg["failure_url"],
            "webmail_domain":  cfg['webmail_domain'],
            "url_after_logout":       f"{ base_url }",
            "issuer":                 f"{ issuer }",
            "authorization_endpoint": f"{ base_url }authorization",
            "token_endpoint":         f"{ base_url }token",
            "jwks_endpoint":          f"{ base_url }cacapoum",
            "logout_endpoint":        f"{ base_url }endsession",
            "introspect_endpoint":    f"{ base_url }token/introspect",
        }

