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

            hosts.append(name)

            config = get(f"/nodes/{node_name}/qemu/{vmid}/config")
            tags = config.get("tags", "")
            description = config.get("description")

            # Essaye de détecter l’IP principale depuis ipconfig0
            ipconfig = config.get("ipconfig0", "")
            ip = None
            if "ip=" in ipconfig:
                ip = ipconfig.split("ip=")[1].split(",")[0]

            # Crée une liste de groupes à partir des tags
            roles = [t.strip() for t in tags.split(";") if t.strip()]
            for role in roles:
                if role not in inventory.inventory:
                    inventory.inventory[role] = {
                        "hosts": []
                    }
                inventory.inventory[role]["hosts"].append(name)


            hostvars = {
                "ansible_host": ip,
                "proxmox_node": node_name,
                "proxmox_vmid": vmid,
                "description": description,
            }

            inventory.inventory["_meta"]["hostvars"][name] = hostvars

    return inventory


if __name__ == '__main__':
    DIMAIL_CONFIG_PATH = os.environ['DIMAIL_CONFIG_PATH']
    DIMAIL_ENV = os.environ['DIMAIL_ENV']

    if len(sys.argv) == 1 or sys.argv[1] == '--list':
        inventory = build_inventory()
        sys.stdout.write(inventory.to_json())
    else:
        sys.stdout.write("{}")
