#!/usr/bin/env python3

import json, os, sys
import importlib
import backend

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

mandatory_roles = [
    "kube",
    "kube_worker",
    "kubectl",
    "solr",
]

class Inventory():
    def __init__(self):
        self.hosts = []
        self.inventory = {
            "all": {
                "hosts": [],
                "vars": {}
            }
        }
        for role in mandatory_roles:
            self.inventory[role] = {
                "hosts": []
            }

        self.env = os.environ["DIMAIL_ENV"]
        self.hosting = os.environ["DIMAIL_HOSTING"]

        try:
            module = importlib.import_module(f".{self.hosting}", "backend")
            sys.modules["provider"] = module
            import provider
        except Exception as e:
            print(f"Failed to import module for {self.hosting}: {e}")
            raise
        self.provider = provider.init()

        hosts = []
    
        for group in ["mecol", self.env, self.hosting]:
            self.inventory[group] = {"hosts": hosts}
        self.inventory["_meta"] = {"hostvars": {}}
    
        # On rentre certains groupes au marteau dans l'inventaire.
        for role in mandatory_roles:
            self.inventory[role] = { "hosts": [] }
    
        servers = self.provider.all_the_machines(self.env)
        # inventory.inventory["debug"] = res
        for name, server in servers.items():
            #metadata = server['metadata']
            #name = metadata['Name']
            hosts.append(name)
            metadata = server.metadata()
    
            hostvars = {}
            hostvars["env"] = self.env
            hostvars["hostname"] = name
            hostvars["ansible_ssh_host"] = metadata.priv_fqdn
            hostvars["priv_fqdn"] = metadata.priv_fqdn
            hostvars["tech_fqdn"] = metadata.tech_fqdn
            
            # ip = res["ip_ids"][server["private_nics"][0]["ipam_ip_ids"][0]]["address"]
            hostvars["private_ip"] = metadata.private_ip
            hostvars["is_public"] = metadata.is_public
            if server.is_public():
                hostvars["public_ip"] = metadata.public_ip
    
            roles = metadata.roles
            for role in roles:
                if role not in self.inventory:
                    self.inventory[role] = { "hosts": [] }
                self.inventory[role]["hosts"].append(name)
    
                if role in role_specific_tags:
                    for tag in role_specific_tags[role]:
                        if getattr(metadata, tag) is None:
                            raise Exception(f"Pour le role '{role}' du serveur '{name}', il faut un '{tag}'")
                        hostvars[tag] = getattr(metadata, tag)
                if role in role_specific_lists:
                    for tag in role_specific_lists[role]:
                        if len(getattr(metadata, tag)) == 0:
                            raise Exception(f"Pour le role '{role}' du server '{name}', il faut une liste '{tag}'")
                        hostvars[tag] = getattr(metadata, tag)
    
            if "kubectl" in roles:
                for app_name in hostvars["kube_app_names"]:
                    hostvars[f"{app_name}_app"] = metadata.kube_apps[app_name].app
                    hostvars[f"{app_name}_kube"] = metadata.kube_apps[app_name].kube

            if "webfront" in roles:
                hostvars["kube_apps"] = metadata.kube_apps
                 
            # Rattachement des volumes
            hostvars["block_dev"] = []
            for volume in server.volumes():
                hostvars["block_dev"].append({
                    "device": volume.device,
                    "mount": volume.mount,
                })

            self.inventory["_meta"]["hostvars"][name] = hostvars

    def to_json(self):
        return json.dumps(self.inventory)

    def write(self):
        sys.stdout.write(self.to_json())


### import json, os, httpx, sys
### import hcl
### 
### ZONES = [ "pl-waw-1", "nl-ams-2", "pl-waw-2" ]
### env_name = os.environ["DIMAIL_ENV"] # "scwdev"
### 
### class Scaleway():
###     def __init__(self,
###         project_id: str,
###         secret_key: str,
###     ):
###         self.url = "https://api.scaleway.com"
###         self.headers = {
###             "X-Auth-Token": secret_key,
###         }
###         self.project_id = project_id
###         self.client = httpx.Client(
###             base_url = self.url,
###             headers = self.headers,
###         )
### 
###     def get_all_json(self,
###         path: str,
###         params: dict,
###         name: str,
###         get_all: bool = True,
###     ):
###         items = []
###         url = f"{self.url}/{path}"
###         page = 1
###         per_page = 50
###         while True:
###             params["page"] = page
###             params["per_page"] = per_page
###             response = self.client.get(
###                 url = path,
###                 params = params,
###             )
###             response.raise_for_status()
###             data = response.json()
###             items += data[name]
###             if len(data[name]) < per_page:
###                 break
###             page = page + 1
###         return items
### 
###     def get_json(self,
###         path: str,
###         params: dict = {},
###     ):
###         response = self.client.get(
###             url = path,
###             params = params,
###         )
###         if response.status_code == 404:
###             return None
###         response.raise_for_status()
###         return response.json()
### 
###     def get_all_servers(self, zones):
###         all_servers = []
###         for zone in zones:
###             all_servers += self.get_all_json(
###                 path = f"/instance/v1/zones/{zone}/servers",
###                 params = {
###                     "project": self.project_id,
###                     "tags": f"env:{env_name}",
###                 },
###                 name = "servers",
###                 get_all = True,
###             )
###         servers = []
###         for server in all_servers:
###             server_id = server["id"]
###             zone      = server["zone"]
###             data      = self.get_json(f"/instance/v1/zones/{zone}/servers/{server_id}/user_data/metadata")
###             if data is None:
###                 # print(f"Pas de metadata pour {server['name']}, on ne le met pas dans l'inventaire.")
###                 continue
###             # print(f"Metadata for {server['name']} = {data}")
###             server["metadata"] = data
###             servers.append(server)
###         return servers
### 
### 
### 
### def get_resources():
###     client = Scaleway(
###         project_id = os.environ["SCW_PROJECT_ID"],
###         secret_key = os.environ["SCW_SECRET_KEY"],
###     )
###     res = {}
###     res["servers"] = client.get_all_servers(zones = ZONES)
###     res["ip_ids"] = {}
###     for server in res["servers"]:
###         for priv_nic in server["private_nics"]:
###             zone = priv_nic["zone"]
###             region = "-".join(zone.split("-")[0:2])
###             for ip_id in priv_nic["ipam_ip_ids"]:
###                 res["ip_ids"][ip_id] = client.get_json(f"/ipam/v1/regions/{region}/ips/{ip_id}")
### 
###     return res
### 
## 
### 
if __name__ == '__main__':
    inventory = Inventory()
    inventory.write()

