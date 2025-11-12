def ox8_access_for_ovh(hostvar):
    ox8_access = {}
    for cluster in hostvar['ox8_kube_apps']:
        if not cluster:
            ox8_access[cluster] = hostvar['openstack']['metadata'][f'{cluster}_access']
    return ox8_access

def kube_apps_for_ovh(hostvar):
    kube_apps = {}
    meta = hostvar['openstack']['metadata']
    apps = []
    if len(meta['kube_apps']) > 0:
        apps = meta['kube_apps'].split(",")
    for app_name in apps:
        app = meta[f"{app_name}_app"]
        kube_apps[app_name] = {
            "access": meta[f"{app_name}_access"],
            "source_cidrs": meta[f"{app_name}_source_cidrs"].split(","),
            "kube": meta[f"{app_name}_kube"],
            "services": meta[f"{app_name}_services"].split(","),
            "targets": meta[f"{app_name}_targets"].split(","),
            "app": app
        }
    return kube_apps

# In the Outscale inventory:
###             if "webfront" in roles:
###                 kube_apps = {}
###                 kube_apps_names = get_tag_as_array(instance, "kube_apps")
###                 for kube_app_name in kube_apps_names:
###                     app = get_tag(instance, f"{kube_app_name}_app")
###                     kube_apps[kube_app_name] = {
###                         "access": get_tag(instance, f"{kube_app_name}_access"),
###                         "source_cidrs": get_tag_as_array(instance,f"{kube_app_name}_source_cidrs"),
###                         "kube": get_tag(instance, f"{kube_app_name}_kube"),
###                         "services": get_tag_as_array(instance, f"{kube_app_name}_services"),
###                         "targets": get_tag_as_array(instance, f"{kube_app_name}_targets"),
###                         "app": app,
###                     }
###                 hostvars["kube_apps"] = kube_apps
### 


def kube_app_facts_for_ovh(hostvar):
    meta = hostvar['openstack']['metadata']
    facts = {}

    kube_app_names = []
    if len(meta['kube_app_names']) > 0:
        kube_app_names = meta['kube_app_names'].split(',')
    facts['kube_app_names'] = kube_app_names

    for app_name in kube_app_names:
        facts[f"{app_name}_app"] = meta[f"{app_name}_app"]
        facts[f"{app_name}_kube"] = meta[f"{app_name}_kube"]
    return facts

# In the Outscale inventory:
###             if "kubectl" in roles:
###                 for app_name in hostvars["kube_app_names"]:
###                     hostvars[f"{app_name}_app"] = get_tag(instance, f"{app_name}_app")
###                     hostvars[f"{app_name}_kube"] = get_tag(instance, f"{app_name}_kube")

