import json, os, httpx, sys

from . import base

ZONES = [ "pl-waw-1", "nl-ams-2", "pl-waw-2" ]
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

    # For a given path, will get all the pages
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

    def get_all_servers(self, env, zones):
        all_servers = []
        for zone in zones:
            all_servers += self.get_all_json(
                path = f"/instance/v1/zones/{zone}/servers",
                params = {
                    "project": self.project_id,
                    "tags": f"env:{env}",
                },
                name = "servers",
                get_all = True,
            )
        return all_servers
#        servers = []
#        return servers

    def get_ipam(self, zone, ipam_id):
        region = "-".join(zone.split("-")[0:2])
        return self.get_json(f"/ipam/v1/regions/{region}/ips/{ipam_id}")

### 
### class Inventory():
###     def __init__(self):
###         self.inventory = {"all": {"hosts": []}}
### 
###     def to_json(self):
###         return json.dumps(self.inventory)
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
### role_specific_tags = {
###     "sql_master":  [ "sql_server_id" ], 
###     "imap_front":  [ "imap_sql" ],
###     "imap_store":  [ "imap_sql" ],
###     "smtp":        [ "smtp_sql" ],
###     "mx":          [ "smtp_sql" ],
###     "api_server":  [ "api_sql" ],
###     "ox":          [ "ox_sql", "ox_name", "ox_store" ],
###     "kube":        [ "kube_flavor" ],
###     "kube_worker": [ "control_plane" ],
### }               
### 
### role_specific_lists = { 
###     "ox":           [ "ox_params" ],
###     "backup_sql" :  [ "backup_sql_src" ],
###     "backup_mail" : [ "backup_mail_src" ],
###     "kubectl":      [ "kubes", "kube_app_names" ],
### }
### 
### def build_inventory(
### ):
###     hosts = []
###     inventory = Inventory()
###     inventory.inventory["all"] = {
###         "vars": {}
###     }
### 
###     for group in ["mecol", os.environ["DIMAIL_HOSTING"], os.environ["DIMAIL_ENV"]]:
###         inventory.inventory[group] = {"hosts": hosts}
###     inventory.inventory["_meta"] = {"hostvars": {}}
### 
###     # On rentre certains groupes au marteau dans l'inventaire.
###     for role in [ "kube", "kube_worker", "kubectl", "solr" ]:
###         inventory.inventory[role] = { "hosts": [] }
### 
###     res = get_resources()
###     # inventory.inventory["debug"] = res
###     for server in res["servers"]:
###         metadata = server['metadata']
###         name = metadata['Name']
###         hosts.append(name)
### 
###         hostvars = {}
###         hostvars["env"] = metadata["env"]
###         hostvars["hostname"] = name
###         hostvars["ansible_ssh_host"] = metadata["priv_fqdn"]
###         hostvars["priv_fqdn"] = metadata["priv_fqdn"]
###         hostvars["tech_fqdn"] = metadata["tech_fqdn"]
###         
## 
###         roles = metadata["roles"]
###         for role in roles:
###             if role not in inventory.inventory:
###                 inventory.inventory[role] = { "hosts": [] }
###             inventory.inventory[role]["hosts"].append(name)
### 
###             if role in role_specific_tags:
###                 for tag in role_specific_tags[role]:
###                     if not tag in metadata:
###                         raise Exception(f"Pour le role '{role}' du serveur '{name}', il faut un '{tag}'")
###                     hostvars[tag] = metadata[tag]
###             if role in role_specific_lists:
###                 for tag in role_specific_lists[role]:
###                     if not tag in metadata or len(metadata[tag]) == 0:
###                         raise Exception(f"Pour le role '{role}' du server '{name}', il faut une liste '{tag}'")
###                     hostvars[tag] = metadata[tag]
### 
###         if "kubectl" in roles:
###             for app_name in hostvars["kube_app_names"]:
###                 hostvars[f"{app_name}_app"] = metadata[f"{app_name}_app"]
###                 hostvars[f"{app_name}_kube"] = metadata[f"{app_name}_kube"]
### 
###         if "webfront" in roles:
###             kube_apps = {}
###             kube_apps_names = metadata["kube_apps"]
###             for kube_app_name in kube_apps_names:
###                 app = metadata[f"{kube_app_name}_app"]
###                 kube_apps[kube_app_name] = {
###                     "access": metadata[f"{kube_app_name}_access"],
###                     "source_cidrs": metadata[f"{kube_app_name}_source_cidrs"],
###                     "kube": metadata[f"{kube_app_name}_kube"],
###                     "services": metadata[f"{kube_app_name}_services"],
###                     "targets": metadata[f"{kube_app_name}_targets"],
###                     "app": app,
###                 }
###             hostvars["kube_apps"] = kube_apps
###          
###         # Rattachement des volumes
###         # lrwxrwxrwx 1 root root 9 Mar 18 17:50 /dev/disk/by-id/scsi-0SCW_sbs_volume-17b75c1d-3b43-4e4f-8e9b-5cd2a44cf7e1 -> ../../sda
###         hostvars["block_dev"] = []
###         for block in metadata["volumes"]:
###             device_id = block["id"].split("/")[1]
###             device_name = f"/dev/disk/by-id/scsi-0SCW_sbs_volume-{device_id}"
###             mount_point = block["mount"]
### 
###             hostvars["block_dev"].append({
###                 "device": device_name,
###                 "mount": mount_point,
###             })
### 
### 
###         inventory.inventory["_meta"]["hostvars"][name] = hostvars
###     return inventory
### 
### if __name__ == '__main__':
###     #DIMAIL_CONFIG_PATH = os.environ['DIMAIL_CONFIG_PATH']
###     #DIMAIL_ENV = os.environ['DIMAIL_ENV']
### 
###     if len(sys.argv) == 1 or sys.argv[1] == '--list':
###         #outscale_fcu = connection()
###         #inventory = get_instances_config(outscale_fcu)
###         #sys.stdout.write(inventory.to_json())
###         sys.stdout.write(build_inventory().to_json())
###     else:
###         sys.stdout.write("{}")
### 

class ScwVolume(base.Volume):
    pass

class ScwMetadata(base.Metadata):
    def __init__(self,
        machine: "ScwMachine",
        json: dict,
    ):
        kube_apps = {}
        if "kubectl" in json["roles"]:
            kube_apps = {}
            for app in json["kube_app_names"]:
                kube_apps[app] = {
                    "app": json[f"{app}_app"],
                    "kube": json[f"{app}_kube"],
                }

        if "webfront" in json["roles"]:
            kube_apps = {}
            for app in json["kube_apps"]:
                kube_apps[app] = {
                    "app": app,
                    "access": json[f"{app}_access"],
                    "source_cidrs": json[f"{app}_source_cidrs"],
                    "kube": json[f"{app}_kube"],
                    "services": json[f"{app}_services"],
                    "targets": json[f"{app}_targets"],
                    "params": json[f"{app}_params"],
                }
        args = json | {
            "machine":   machine,
            "name":      json["Name"],
            "is_public": json["Is_public"],
            "kube_apps": kube_apps,
        }
        if args["is_public"]:
            args["public_ip"] = machine.public_ip()
        else:
            args["public_ip"] = None
        args["private_ip"] = machine.private_ip()
        
        super().__init__(**args)

class ScwMachine(base.Machine):
    def __init__(self,
        backend: "ScalewayBackend",
        json: dict,
    ):
        self.backend = backend
        self.id = json["id"]
        self.zone = json["zone"]
        self.json = json
        data      = self.backend.client.get_json(f"/instance/v1/zones/{self.zone}/servers/{self.id}/user_data/metadata")
        if data is None:
            raise Exception(f"Le serveur uuid={server_id}, zone={zone} n'a pas de metadata")
        self.meta = data

    def volumes(self):
        # lrwxrwxrwx 1 root root 9 Mar 18 17:50 /dev/disk/by-id/scsi-0SCW_sbs_volume-17b75c1d-3b43-4e4f-8e9b-5cd2a44cf7e1 -> ../../sda
        volumes = []
        for block in self.meta["volumes"]:
            device_id = block["id"].split("/")[1]
            device_name = f"/dev/disk/by-id/scsi-0SCW_sbs_volume-{device_id}"
            mount_point = block["mount"]
            volumes.append(ScwVolume(
                device = device_name,
                mount = mount_point,
            ))
        return volumes

    def metadata(self) -> base.Metadata:
        if hasattr(self, "_metadata"):
            return self._metadata

        server_id = self.id
        name      = self.json["name"]
        zone      = self.zone
        data      = self.backend.client.get_json(f"/instance/v1/zones/{zone}/servers/{server_id}/user_data/metadata")
        if data is None:
            raise Exception(f"Le serveur {name}, uuid={server_id}, zone={zone} n'a pas de metadata")
        self._metadata = ScwMetadata(
            machine = self,
            json = data,
        )
        return self._metadata

    def is_public(self) -> bool:
        return self.meta["Is_public"]

    def public_ip(self) -> str:
        if self.is_public():
            return self.json["public_ip"]["address"]
        else:
            return None

    def private_ip(self) -> str:
        if not hasattr(self, "ipam"):
            ipam_id = self.json["private_nics"][0]["ipam_ip_ids"][0]
            zone    = self.json["private_nics"][0]["zone"]
            self.ipam = self.backend.client.get_ipam(zone, ipam_id)

        return self.ipam["address"].split("/")[0]

class ScalewayBackend(base.Backend):
    def __init__(self,
        project_id: str,
        secret_key: str,
    ):
        self.client = Scaleway(
            project_id = project_id,
            secret_key = secret_key,
        )

    def all_the_machines(self, env) -> dict[str,base.Machine]:
        if not hasattr(self, 'machines'):
            self.machines = {}
            servers = self.client.get_all_servers(env, ZONES)
            for srv in servers:
                machine = ScwMachine(
                    backend = self,
                    json = srv,
                )
                name = machine.name()
                self.machines[name] = machine
        return self.machines

def init():
    project_id = os.environ["SCW_PROJECT_ID"]
    secret_key = os.environ["SCW_SECRET_KEY"]
    return ScalewayBackend(
        project_id = project_id,
        secret_key = secret_key,
    )
