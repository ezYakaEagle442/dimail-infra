
def oidc_config(groups, hostvars):
    anyhost = groups['mecol'][0]
    use_dimail = hostvars[anyhost]['features']['use_dimail_oidc']
    use_direct = hostvars[anyhost]['features']['use_direct_oidc']
    if use_dimail and use_direct:
        raise Exception("The two features 'use_dimail_oidc' and 'use_direct_oidc' are exclusive one of the other. Choose.")
    if use_dimail or use_direct:
        # Je veux trouver un serveur OX avec le paramètre 'oidc'
        if 'ox' not in groups:
            raise Exception("The is no OX server, but you activated OIDC. Too weird for me.")
        found = False
        for ox in groups['ox']:
            if 'ox_params' not in hostvars[ox]:
                raise Exception(f"There is an OX server, {ox}, which does not have an 'ox_params'. Can't handle that.")
            if 'oidc' in hostvars[ox]['oidc']:
                found = True
        if not found:
            raise Exception("You activated OIDC, but no OX server is using it. How can that work properly ?")

    if not use_dimail and not use_direct:
        return {
            "client_id": None,
            "client_secret": None,
            "keycloak_domain": None,
            "keycloak_realm": None,
            "webmail_domain": None,
            "client_hosts": None,
            "failure_url": "https://www.youtube.com/watch?v=xvFZjo5PgG0"
            "url_after_logout"
        }

    if use_direct:
        cfg = hostvars[anyhost]['direct_oidc']
        return {
            "client_id":       cfg["client_id"],
            "client_secret":   cfg["client_secret"],
#            "keycloak_domain": cfg["keycloak_domain"],
#            "keycloak_realm":  cfg["keycloak_realm"],
            "webmail_domain":  cfg["webmail_domain"],
            "client_hosts":    cfg["client_hosts"],
            "failure_url":     cfg["failure_url"],
            "url_after_logout": True,
            "issuer":                 f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }",
            "authorization_endpoint": f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/auth",
            "token_endpoint":         f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/token",
            "jwks_endpoint":          f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/certs",
            "logout_endpoint":        f"https://{ cfg['keycloak_domain'] }/realms/{ cfg['keycloak_realm'] }/protocol/openid-connect/logout",
        }

    if use_dimail:
        cfg = hostvars[anyhost]['dimail_oidc']
        issuer = cfg["issuer"]
        if not issuer.endswith('/'):
            issuer += '/'
        return {
            "client_id":       cfg['ox7_client_id']
            "client_secret":   cfg['ox7_client_secret']
            "failure_url":     cfg["failure_url"],
            "url_after_logout":       f"{ issuer }",
            "issuer":                 f"{ issuer }",
            "authorization_endpoint": f"{ issuer }authorization",
            "token_endpoint":         f"{ issuer }token"
            "jwks_endpoint":          f"{ issuer }cacapoum",
            "logout_endpoint":        f"{ issuer }endsession",
        }

