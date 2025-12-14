#!/usr/bin/env python3

import json
import os, sys
from pyVim.connect import SmartConnect, Disconnect
from pyVmomi import vim
import ssl

# tags associations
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

class Inventory():
    def __init__(self):
        self.inventory =  {"all": {"hosts": []}, "_meta": {"hostvars": {}}}

    def to_json(self):
        return json.dumps(self.inventory)

VSPHERE_USER = os.getenv("VSPHERE_USER")
VSPHERE_PASSWORD = os.getenv("VSPHERE_PASSWORD")
VSPHERE_SERVER = os.getenv("VSPHERE_SERVER")
VSPHERE_ALLOW_UNVERIFIED_SSL = os.getenv("VSPHERE_ALLOW_UNVERIFIED_SSL") == "true"

if VSPHERE_ALLOW_UNVERIFIED_SSL:
    context = ssl._create_unverified_context()
else:
    context = ssl._create_verified_context()

si = SmartConnect(
    host=VSPHERE_SERVER,
    user=VSPHERE_USER,
    pwd=VSPHERE_PASSWORD,
    sslContext=context
)

content = si.RetrieveContent()

def get_obj(content, vimtype, name):
    container = content.viewManager.CreateContainerView(
        content.rootFolder, vimtype, True)
    for obj in container.view:
        if obj.name == name:
            return obj
    return None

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

def build_inventory():
    inventory = Inventory()
    hosts = []
    pool = get_obj(content, [vim.ResourcePool], "resource")

    if pool is None:
        raise("Resource poolintrouvable")

    for group in ["mecol", os.environ["DIMAIL_HOSTING"], os.environ["DIMAIL_ENV"]]:
        inventory.inventory[group] = {"hosts": hosts}
 
    for vm in pool.vm:
        name = vm.config.name
        description = json.loads(vm.config.annotation)

        # Premières hostvars
        hostvars = {
            "private_ip": description["ip"],
            "public_ip": description["ip"],
            "ansible_ssh_host": description["ip"],
            "tech_fqdn": description['tech_fqdn'],
            "priv_fqdn": description['priv_fqdn'],
            "env": description['env'],
            "hostname": name,
        }

        # Populate roles in inventory
        for role in description["roles"]:
            if role not in inventory.inventory:
                inventory.inventory[role] = {
                    "hosts": []
                }
            inventory.inventory[role]["hosts"].append(name)
            if role in role_specific_tags:
                for tag in role_specific_tags[role]:
                    val = description.get(tag)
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

        if "kubectl" in description["roles"]:
            for app_name in hostvars["kube_app_names"]:
                hostvars[f"{app_name}_app"] = description[f"{app_name}_app"]
                hostvars[f"{app_name}_kube"] = description[f"{app_name}_kube"]
 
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

        if "webfront" in description["roles"]:
            kube_apps = {}
            kube_apps_names = description["kube_apps"]
            for kube_app_name in kube_apps_names:
                app = description[f"{kube_app_name}_app"]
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
