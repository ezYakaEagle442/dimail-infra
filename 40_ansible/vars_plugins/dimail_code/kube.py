def kubes_info(groups, hostvars):
    res = {}
    for kube_name in groups['kube']:
        kube_info = {}
        kube_info['workers'] = []
        for worker_name in groups['kube_worker']:
            if hostvars[worker_name]['control_plane'] != kube_name:
                continue
            kube_info['workers'].append(worker_name)
        kube_info['nb_hosts'] = len(kube_info['workers'])+1
        res[kube_name] = kube_info
    return res 
