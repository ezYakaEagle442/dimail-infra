#!/usr/bin/env python3

import libvirt
import json
import os
import sys
from xml.etree import ElementTree as ET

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

def get_metadatas():
    conn = libvirt.open("qemu:///system")
    metadatas = {}
 
    domain_ids = conn.listDomainsID()
    for id in domain_ids:
        dom = conn.lookupByID(id)
        xml_str = dom.metadata(
            libvirt.VIR_DOMAIN_METADATA_ELEMENT,
            "https://example.com/ansible",
            0
        )
        root = ET.fromstring(xml_str)
        metadata = json.loads(root.text)
        metadatas[metadata['Name']] = metadata
    return metadatas

class Inventory():
    def __init__(self):
        self.inventory = {"all": {"hosts": []}}

    def to_json(self):
        return json.dumps(self.inventory)

def build_inventory():
    inventory = Inventory()
    metadatas = get_metadatas()
    hosts = [name for name in metadatas.keys()]

    inventory.inventory["all"] = {
        "vars": {}
    }

    # on ajoute les groupes standards à toutes les machines
    for group in ["mecol", os.environ["DIMAIL_HOSTING"], os.environ["DIMAIL_ENV"]]:
        inventory.inventory[group] = {"hosts": hosts}

    inventory.inventory["_meta"] = {"hostvars": {}}

    for metadata in metadatas.values():
         roles = metadata["roles"]
         name = metadata['Name']

         # Premières hostvars
         hostvars = {
             "private_ip": metadata['private_ip'],
             "public_ip": metadata['public_ip'],
             "ansible_ssh_host": metadata['priv_fqdn'],
             "tech_fqdn": metadata['tech_fqdn'],
             "priv_fqdn": metadata['priv_fqdn'],
             "env": metadata['env'],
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
                     val = metadata[tag]
                     if val == "" or val is None:
                         raise Exception(f"Pour le role '{role}' du serveur '{name}', il faut un '{tag}'")
                     hostvars[tag] = val
             if role in role_specific_lists:
                 for tag in role_specific_lists[role]:
                     val = metadata[tag]
                     if len(val) == 0:
                         raise Exception(f"Pour le role '{role}' du server '{name}', il faut une liste '{tag}'")
                     hostvars[tag] = val
         inventory.inventory["_meta"]["hostvars"][name] = hostvars

         if "kubectl" in roles:
             for app_name in hostvars["kube_app_names"]:
                 hostvars[f"{app_name}_app"] = metadata[f"{app_name}_app"]
                 hostvars[f"{app_name}_kube"] = metadata[f"{app_name}_kube"]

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
             kube_apps_names = metadata["kube_apps"]
             for kube_app_name in kube_apps_names:
                 app = metadata[f"{kube_app_name}_app"]
                 kube_apps[kube_app_name] = {
                     "access": metadata[f"{kube_app_name}_access"],
                     "source_cidrs": metadata[f"{kube_app_name}_source_cidrs"],
                     "kube": metadata[f"{kube_app_name}_kube"],
                     "services": metadata[f"{kube_app_name}_services"],
                     "targets": metadata[f"{kube_app_name}_targets"],
                     "app": app,
                 }
             hostvars["kube_apps"] = kube_apps

         # check for public IP
         is_public =  metadata["Is_public"]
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
