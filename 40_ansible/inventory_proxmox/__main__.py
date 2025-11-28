#!/usr/bin/env python3

import json
import os
import sys
import requests

class Inventory():
    def __init__(self):
        self.inventory = {"all": {"hosts": []}}

    def to_json(self):
        return json.dumps(self.inventory)

PROXMOX_VE_ENDPOINT = os.getenv("PROXMOX_VE_ENDPOINT") + 'api2/json/'
PROXMOX_VE_API_TOKEN = os.getenv("PROXMOX_VE_API_TOKEN")
PROXMOX_VE_USERNAME = os.getenv("PROXMOX_VE_USERNAME")
PROXMOX_VE_INSECURE = os.getenv("PROXMOX_VE_INSECURE") == "true"

headers = {
    "Authorization": f"PVEAPIToken={PROXMOX_VE_API_TOKEN}"
}

role_specific_tags = {
    "sql_master":  [ "sql_server_id" ],
    "imap_front":  [ "imap_sql" ],
    "imap_store":  [ "imap_sql" ],
    "smtp":        [ "smtp_sql" ],
    "mx":          [ "smtp_sql" ],
    "api_server":  [ "api_sql" ],
    "ox":          [ "ox_sql", "ox_name", "ox_store" ],
    "kube":        [ "kube_flavor" ],
    "kube_worker": [ "control_plane" ],
}

role_specific_lists = {
    "ox":           [ "ox_params" ],
    "backup_sql" :  [ "backup_sql_src" ],
    "backup_mail" : [ "backup_mail_src" ],
    "kubectl":      [ "kubes", "kube_app_names" ],
}

def get(path):
    r = requests.get(f"{PROXMOX_VE_ENDPOINT}{path}", headers=headers, verify=not PROXMOX_VE_INSECURE)
    r.raise_for_status()
    return r.json()["data"]

def build_inventory():
    inventory = Inventory()
    hosts = []
    nodes = get("nodes")

    inventory.inventory["all"] = {
        "vars": {}
    }

    for group in ["mecol", os.environ["DIMAIL_HOSTING"], os.environ["DIMAIL_ENV"]]:
        inventory.inventory[group] = {"hosts": hosts}

    inventory.inventory["_meta"] = {"hostvars": {}}

    for node in nodes:
        node_name = node["node"]
        try:
            vms = get(f"/nodes/{node_name}/qemu")
        except:
            continue

        for vm in vms:
            vmid = vm["vmid"]
            name = vm["name"]

            config = get(f"/nodes/{node_name}/qemu/{vmid}/config")
            tags = config.get("tags", "")
            description = json.loads(config.get("description"))
            # Essaye de détecter l’IP principale depuis ipconfig0
            # TODO: cela ne va pas gérer correctement l'hypothèse d'ip publiques…
            ipconfig = config.get("ipconfig0", "")
            ip = None
            if "ip=" in ipconfig:
                ip = ipconfig.split("ip=")[1].split(",")[0][0:-3]

            # Crée une liste de groupes à partir des tags
            roles = [t.strip() for t in tags.split(";") if t.strip()]

            # Premières hostvars
            hostvars = {
                "private_ip": ip,
                "public_ip": ip,
                "ansible_ssh_host": ip,
                "tech_fqdn": description['tech_fqdn'],
                "priv_fqdn": description['priv_fqdn'],
                "env": description['env'],
                "hostname": name,
            }

            # Populate roles in inventory
            for role in roles:
                if role not in inventory.inventory:
                    inventory.inventory[role] = {
                        "hosts": []
                    }
                inventory.inventory[role]["hosts"].append(name)
                if role in role_specific_tags:
                    for tag in role_specific_tags[role]:
                        val = description[tag]
                        if val == "" or val is None:
                            raise Exception(f"Pour le role '{role}' du serveur '{name}', il faut un '{tag}'")
                        hostvars[tag] = val
                if role in role_specific_lists:
                    for tag in role_specific_lists[role]:
                        val = description[tag]
                        if len(val) == 0:
                            raise Exception(f"Pour le role '{role}' du server '{name}', il faut une liste '{tag}'")
                        hostvars[tag] = val
            inventory.inventory["_meta"]["hostvars"][name] = hostvars

            if "kubectl" in roles:
                for app_name in hostvars["kube_app_names"]:
                    hostvars[f"{app_name}_app"] = get_tag(instance, f"{app_name}_app")
                    hostvars[f"{app_name}_kube"] = get_tag(instance, f"{app_name}_kube")

            # TODO: populate storage information
            # outscale way of life below
            # blocks = instance["BlockDeviceMappings"]
            # hostvars["block_dev"] = []
            # for block in blocks:
            #     device_name = block["DeviceName"]
            #     vid = block["Ebs"]["VolumeId"]
            #     if vid not in volume_ids:
            #         # Si ce n'est pas un volume externe, ça ne nous intéresse pas.
            #         continue
            #     mount_point = get_tag(instance, f"Mount[{device_name}]")
            #
            #     hostvars["block_dev"].append({
            #         "device": device_name,
            #         "mount": mount_point,
            #     })

            if "webfront" in roles:
                kube_apps = {}
                kube_apps_names = description["kube_apps"]
                for kube_app_name in kube_apps_names:
                    app = get_tag(instance, f"{kube_app_name}_app")
                    kube_apps[kube_app_name] = {
                        "access": description[f"{kube_app_name}_access"],
                        "source_cidrs": description[f"{kube_app_name}_source_cidrs"],
                        "kube": description[f"{kube_app_name}_kube"],
                        "services": description[f"{kube_app_name}_services"],
                        "targets": description[f"{kube_app_name}_targets"],
                        "app": app,
                    }
                hostvars["kube_apps"] = kube_apps

            # check for public IP
            is_public =  description["Is_public"]
            if is_public is not None and is_public == "no":
                hostvars["is_public"] = False
            else:
                hostvars["is_public"] = True
    return inventory


if __name__ == '__main__':
    DIMAIL_CONFIG_PATH = os.environ['DIMAIL_CONFIG_PATH']
    DIMAIL_ENV = os.environ['DIMAIL_ENV']

    if len(sys.argv) == 1 or sys.argv[1] == '--list':
        inventory = build_inventory()
        sys.stdout.write(inventory.to_json())
    else:
        sys.stdout.write("{}")
