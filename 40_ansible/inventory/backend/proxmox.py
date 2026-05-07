import os 
import json
import requests

from . import base

class ProxmoxVolume(base.Volume):
    pass

class ProxmoxMetadata(base.Metadata):
    def __init__(self,
        machine: "ProxmoxMachine",
        json: dict,
    ):
        kube_apps = {}
        if "kubectl" in json["roles"]:
            for app in json["kube_app_names"]:
                kube_apps[app] = {
                    "app": json[f"{app}_app"],
                    "kube": json[f"{app}_kube"],
                    "params": json[f"{app}_params"],
                }

        if "webfront" in json["roles"]:
            for app in json["kube_apps"]:
                kube_apps[app] = {
                    "app": app,
                    "access": json[f"{app}_access"],
                    "source_cidrs": json[f"{app}_source_cidrs"],
                    "kube": json[f"{app}_kube"],
                    "services": json[f"{app}_services"],
                    "targets": json[f"{app}_targets"],
                }

        args = json | {
            "machine": machine,
            "name": machine.name(),
            "is_public": machine.is_public(),
            "private_ip": machine.private_ip(),
            "public_ip": machine.public_ip(),
            "ansible_ssh_host": machine.private_ip(),
            "hostname": machine.name(),
            "kube_apps": kube_apps,
        }
   
        super().__init__(**args)

class ProxmoxMachine(base.Machine):
    def __init__(self,
        backend: "ProxmoxBackend",
        name: str,
        node: str,
        vmid: str,
    ):
        self.backend = backend
        self._name = name

        config = self.backend.get(f"/nodes/{node}/qemu/{vmid}/config")
        if not "description" in config:
            raise Exception(f"On a une vm, {name}, qui n'a pas de configuration. C'est pas bien.")
        try:
            description = json.loads(config["description"])
        except Exception as e:
            raise Exception(f"Je n'arrive pas à lire la description pour la vm {name}: {e}.")

        self.config = config
        self.meta = description

        # Essaye de détecter l’IP principale depuis ipconfig0
        # TODO: cela ne va pas gérer correctement l'hypothèse d'ip publiques…
        if not "ipconfig0" in config:
            raise Exception(f"Je ne trouve pas la config réseau de la vm {name}.")
        ipconfig = {}
        tmp = config["ipconfig0"]
        for item in tmp.split(","):
            key, val = item.split("=")
            ipconfig[key] = val

        self._private_ip = ipconfig["ip"]

        self.roles = description["roles"]

    def name(self) -> str:
        return self._name

    def is_public(self) -> bool:
        return False

    def public_ip(self):
        return None

    def private_ip(self):
        return self._private_ip
 
    def metadata(self):
        if hasattr(self, "_metadata"):
            return self._metadata

        self._metadata = ProxmoxMetadata(
            machine = self,
            json = self.meta,
        )
        return self._metadata

    def volumes(self) -> list[ProxmoxVolume]:
        return []
###          # TODO: populate storage information
###          # outscale way of life below
###          # blocks = instance["BlockDeviceMappings"]
###          # hostvars["block_dev"] = []
###          # for block in blocks:
###          #     device_name = block["DeviceName"]
###          #     vid = block["Ebs"]["VolumeId"]
###          #     if vid not in volume_ids:
###          #         # Si ce n'est pas un volume externe, ça ne nous intéresse pas.
###          #         continue
###          #     mount_point = get_tag(instance, f"Mount[{device_name}]")
###          #
###          #     hostvars["block_dev"].append({
###          #         "device": device_name,
###          #         "mount": mount_point,
###          #     })

class ProxmoxBackend(base.Backend):
    def __init__(self,
        endpoint: str,
        api_token: str,
        insecure: bool = False,
    ):
        self.endpoint = endpoint
        self.api_token = api_token
        self.headers = {
            "Authorization": f"PVEAPIToken={self.api_token}",
        }
        self.insecure = insecure

    def get(self,
        path: str,
    ):
        r = requests.get(
            f"{self.endpoint}api2/json/{path}",
            headers = self.headers,
            verify = not self.insecure,
        )
        r.raise_for_status()
        return r.json()["data"]

    def get_resources(self,
        type: str,
        tag: str | None,
    ):
        all_res = self.get(f"cluster/resources?type={type}")
        resources = []
        for res in all_res:
            if tag is not None:
                if not "tags" in res:
                    continue
                tags = res["tags"].split(";")
                if not tag in tags:
                    continue
            resources.append(res)
        return resources

    def all_the_machines(self,
        env_name: str,
    ) -> dict[str, ProxmoxMachine]:
        if hasattr(self, "machines"):
            return self.machines

        machines = {}
        vms = self.get_resources(type = "vm", tag = f"env-{env_name}")

        for vm in vms:
            node_name = vm["node"]
            vmid = vm["vmid"]
            name = vm["name"]

            machines[name] = ProxmoxMachine(
                backend = self,
                name = name,
                node = node_name,
                vmid = vmid,
            )
   
        self.machines = machines
        return self.machines

def init():
    endpoint = os.getenv("PROXMOX_VE_ENDPOINT")
    api_token = os.getenv("PROXMOX_VE_API_TOKEN")
    insecure = os.getenv("PROXMOX_VE_INSECURE") == "true"
    return ProxmoxBackend(
        endpoint = endpoint,
        api_token = api_token,
        insecure = insecure,
    )


