#!/usr/bin/env python3

import json, os, httpx, sys
import hcl

# ORGA_ID = ""
project_id = "e4869aa7-5801-4a85-88ab-1f6d2dc2e84b"
ZONES = [ "pl-waw-1", "nl-ams-2", "pl-waw-2" ]
env_name = "scwdev"

class Scaleway():
    def __init__(self,
        project_id: str,
        secret_key: str,
    ):
        self.url = "https://api.scaleway.com"
        self.headers = {
            "X-Auth-Token": secret_key,
        }
        self.project_id = project_id
        self.client = httpx.Client(
            base_url = self.url,
            headers = self.headers,
        )

    def get_all_json(self,
        path: str,
        params: dict,
        name: str,
        get_all: bool = True,
    ):
        items = []
        url = f"{self.url}/{path}"
        page = 1
        per_page = 50
        while True:
            params["page"] = page
            params["per_page"] = per_page
            response = self.client.get(
                url = path,
                params = params,
            )
            response.raise_for_status()
            data = response.json()
            items += data[name]
            if len(data[name]) < per_page:
                break
            page = page + 1
        return items

    def get_json(self,
        path: str,
        params: dict = {},
    ):
        response = self.client.get(
            url = path,
            params = params,
        )
        if response.status_code == 404:
            return None
        response.raise_for_status()
        return response.json()

    def get_all_servers(self, zones):
        all_servers = []
        for zone in zones:
            all_servers += self.get_all_json(
                path = f"/instance/v1/zones/{zone}/servers",
                params = {
                    "project": self.project_id,
                    "tags": f"env:{env_name}",
                },
                name = "servers",
                get_all = True,
            )
        servers = []
        for server in all_servers:
            server_id = server["id"]
            zone      = server["zone"]
            data      = self.get_json(f"/instance/v1/zones/{zone}/servers/{server_id}/user_data/metadata")
            if data is None:
                # print(f"Pas de metadata pour {server['name']}, on ne le met pas dans l'inventaire.")
                continue
            # print(f"Metadata for {server['name']} = {data}")
            server["metadata"] = data
            servers.append(server)
        return servers


class Inventory():
    def __init__(self):
        self.inventory = {"all": {"hosts": []}}

    def to_json(self):
        return json.dumps(self.inventory)


def get_resources():
    client = Scaleway(
        project_id = project_id,
        secret_key = os.environ["SCW_SECRET_KEY"],
    )
    res = {}
    res["servers"] = client.get_all_servers(zones = ZONES)
    res["ip_ids"] = {}
    for server in res["servers"]:
        for priv_nic in server["private_nics"]:
            zone = priv_nic["zone"]
            region = "-".join(zone.split("-")[0:2])
            for ip_id in priv_nic["ipam_ip_ids"]:
                res["ip_ids"][ip_id] = client.get_json(f"/ipam/v1/regions/{region}/ips/{ip_id}")

    return res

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

def build_inventory(
):
    hosts = []
    inventory = Inventory()
    inventory.inventory["all"] = {
        "vars": {}
    }

    for group in ["mecol", os.environ["DIMAIL_HOSTING"], os.environ["DIMAIL_ENV"]]:
        inventory.inventory[group] = {"hosts": hosts}
    inventory.inventory["_meta"] = {"hostvars": {}}

    # On rentre certains groupes au marteau dans l'inventaire.
    for role in [ "kube", "kube_worker", "kubectl", "solr" ]:
        inventory.inventory[role] = { "hosts": [] }

    res = get_resources()
    # inventory.inventory["debug"] = res
    for server in res["servers"]:
        metadata = server['metadata']
        name = metadata['Name']
        hosts.append(name)

        hostvars = {}
        hostvars["env"] = metadata["env"]
        hostvars["hostname"] = name
        hostvars["ansible_ssh_host"] = metadata["priv_fqdn"]
        hostvars["priv_fqdn"] = metadata["priv_fqdn"]
        hostvars["tech_fqdn"] = metadata["tech_fqdn"]
        
        ip = res["ip_ids"][server["private_nics"][0]["ipam_ip_ids"][0]]["address"]
        hostvars["private_ip"] = ip.split("/")[0]
        hostvars["is_public"] = metadata["Is_public"]
        if metadata["Is_public"]:
            hostvars["public_ip"] = server["public_ip"]["address"]
            # hostvars["public_ip"] = server["public_ips"][0]["address"]

        roles = metadata["roles"]
        for role in roles:
            if role not in inventory.inventory:
                inventory.inventory[role] = { "hosts": [] }
            inventory.inventory[role]["hosts"].append(name)

            if role in role_specific_tags:
                for tag in role_specific_tags[role]:
                    if not tag in metadata:
                        raise Exception(f"Pour le role '{role}' du serveur '{name}', il faut un '{tag}'")
                    hostvars[tag] = metadata[tag]
            if role in role_specific_lists:
                for tag in role_specific_lists[role]:
                    if not tag in metadata or len(metadata[tag]) == 0:
                        raise Exception(f"Pour le role '{role}' du server '{name}', il faut une liste '{tag}'")
                    hostvars[tag] = metadata[tag]

        if "kubectl" in roles:
            for app_name in hostvars["kube_app_names"]:
                hostvars[f"{app_name}_app"] = get_tag(instance, f"{app_name}_app")
                hostvars[f"{app_name}_kube"] = get_tag(instance, f"{app_name}_kube")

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
         
        # Rattachement des volumes
        # lrwxrwxrwx 1 root root 9 Mar 18 17:50 /dev/disk/by-id/scsi-0SCW_sbs_volume-17b75c1d-3b43-4e4f-8e9b-5cd2a44cf7e1 -> ../../sda
        hostvars["block_dev"] = []
        for block in metadata["volumes"]:
            device_id = block["id"].split("/")[1]
            device_name = f"/dev/disk/by-id/scsi-0SCW_sbs_volume-{device_id}"
            mount_point = block["mount"]

            hostvars["block_dev"].append({
                "device": device_name,
                "mount": mount_point,
            })


        inventory.inventory["_meta"]["hostvars"][name] = hostvars
    return inventory

if __name__ == '__main__':
    #DIMAIL_CONFIG_PATH = os.environ['DIMAIL_CONFIG_PATH']
    #DIMAIL_ENV = os.environ['DIMAIL_ENV']

    if len(sys.argv) == 1 or sys.argv[1] == '--list':
        #outscale_fcu = connection()
        #inventory = get_instances_config(outscale_fcu)
        #sys.stdout.write(inventory.to_json())
        sys.stdout.write(build_inventory().to_json())
    else:
        sys.stdout.write("{}")

