def kube_apps(groups, hostvars):
    apps = []
    kubectls = groups['kubectl']
    webfront = groups['webfront'][0]

    for kubectl in kubectls:
        hostvar = hostvars[kubectl]
        for app_name in hostvar['kube_apps']:
            domain_prefix = 'apps'
            if hostvar[f"{app_name}_app"] == 'ox8':
                domain_prefix = 'ox8'
            app = {
                "name": app_name,
                "app": hostvar[f"{app_name}_app"],
                "domain_prefix": domain_prefix,
            }
            apps.append(app)
    return apps
