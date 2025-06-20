def all_kube_apps(groups, hostvars):
    apps = {}
    kubectls = groups['kubectl']
    webfront = groups['webfront'][0]
    host_domain = hostvars[webfront]['host_domain']['name']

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
                "kube": hostvar[f"{app_name}_kube"],
            }

            apps[app_name] = app

    for ox8_cluster in hostvars[webfront]['ox8_clusters']:
        if ox8_cluster not in apps:
            app = {
                "app": "ox8",
                "domain_prefix": "ox8",
                "access": "external",
                "kube": f"{app_name}.ox8.{host_domain}",
            }
            apps[ox8_cluster] = app

    return apps

def kube_apps_for_app(groups, hostvars):
    kube_apps = all_kube_apps(groups, hostvars)
    kube_apps_for_app = {}

    for kube_app_name, kube_app in kube_apps:
        if kube_app.app not in kube_apps_for_app:
             kube_apps_for_app[kube_app.app] = []
        kube_apps_for_app[kube_app.app].append(kube_app)

    return kube_apps_for_app
