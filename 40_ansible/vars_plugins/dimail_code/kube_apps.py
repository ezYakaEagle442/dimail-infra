def all_kube_apps(groups, hostvars):
    apps = {}
    kubectls = groups['kubectl']
    webfront = groups['webfront'][0]

    for kubectl in kubectls:
        hostvar = hostvars[kubectl]
        for app_name in hostvar['kube_apps']:

            domain_prefix = 'apps'
            if hostvar[f"{app_name}_app"] == 'ox8':
                domain_prefix = 'ox8'

            app = {
                "app": hostvar[f"{app_name}_app"],
                "domain_prefix": domain_prefix,
                "access": "internal",
            }

            apps[app_name] = app

    for ox8_cluster in hostvars[webfront]['ox8_clusters']:
        if ox8_cluster not in apps:
            app = {
                "app": "ox8",
                "domain_prefix": "ox8",
                "access": "external"
            }
            apps[ox8_cluster] = app

    return apps
