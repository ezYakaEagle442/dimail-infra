def ox8_access_for_ovh(hostvar):
    ox8_access = {}
    for cluster in hostvar['ox8_clusters']:
        ox8_access[cluster] = hostvar['openstack']['metadata'][f'{cluster}_access']
    return ox8_access

