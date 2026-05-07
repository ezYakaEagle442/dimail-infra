import novaclient.client
import os
# import ovh

from . import base

class OvhVolume(base.Volume):
    pass

class OvhMetadata(base.Metadata):
    def __init__(self,
        machine: "OvhMachine",
        data: dict,
    ):
        args = data | {
            "machine": machine
        }
        super().__init__(**args)

class OvhMachine(base.Machine):
    def __init__(self,
        backend: "OvhBackend",
        name: str,
        data: dict,
    ):
        self.backend = backend
        self._name = name
        self.data = data

        self._is_public = False
        if data["metadata"]["Is_public"] == "true":
            self._is_public = True
        self._public_ip = None
        if self._is_public:
            self._public_ip = data["metadata"]["public_ip"]
        self._private_ip = data["addresses"]["backend-network"][0]["addr"]

    def metadata(self) -> OvhMetadata:
        if hasattr(self, "_metadata"):
            return self._metadata

        _data = self.data["metadata"]
        data = _data | {
            "name": self.name(),
            "is_public": self.is_public(),
            "private_ip": self.private_ip(),
        }
        if self.is_public():
            data["public_ip"] = self.public_ip()

        data["roles"] = _data["roles"].split(",")
        for role in data["roles"]:
            if role in base.role_specific_lists:
                for key in base.role_specific_lists[role]:
                    if not key in _data:
                        raise Exception(f"Metadata '{key}' is mandatory for role '{role}' and must be a list")
                    data[key] = _data[key].split(",")

        if "kube" in data["roles"]:
            kube_apps = {}
            app_names = data["kube_app_names"]
            for app in app_names:
                kube_apps[app] = {
                    "access": _data.get(f"{app}_access", None),
                    "source_cidrs": _data[f"{app}_source_cidrs"].split(","),
                    "kube": _data[f"{app}_kube"],
                    "services": _data[f"{app}_services"].split(","),
                    "targets": _data[f"{app}_targets"].split(","),
                    "app": _data[f"{app}_app"],
                    "params": _data[f"{app}_params"],
                }
            data["kube_apps"] = kube_apps

        self._metadata = OvhMetadata(
            machine = self,
            data = data
        )
        return self._metadata

    def volumes(self) -> list[OvhVolume]:
        if hasattr(self, "_volumes"):
            return self._volumes

        volumes = []
        for key, value in self.data["metadata"].items():
            if not key.startswith("mount_"):
                continue
            uuid = key[6:]
            volumes.append(OvhVolume(
                device = f"/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_{uuid}",
                mount = value,
            ))
        self._volumes = volumes
        return self._volumes

    def name(self) -> str:
        return self._name

    def is_public(self) -> bool:
        return self._is_public

    def public_ip(self) -> str:
        return self._public_ip

    def private_ip(self) -> str:
        return self._private_ip

class OvhBackend(base.Backend):
    def __init__(self,
    ):
###         self.client = ovh.Client(
###             endpoint='ovh-eu',
###             application_key = os.environ["OVH_APPLICATION_KEY"],
###             application_secret = os.environ["OVH_APPLICATION_SECRET"],
###             consumer_key = os.environ["OVH_CONSUMER_KEY"],
###         )
###         print("Welcome", self.client.get('/me')['firstname'])
### 

        self.regions = os.environ["OS_REGION_NAME"].split(",")
        self.client = {}
        for region in self.regions:
            self.client[region] = novaclient.client.Client(
                version = "2",
                username = os.environ["OS_USERNAME"],
                password = os.environ["OS_PASSWORD"],
                project_id = os.environ["OS_PROJECT_ID"],
                auth_url = os.environ["OS_AUTH_URL"],
                project_domain_name = os.environ["OS_PROJECT_DOMAIN_NAME"],
                user_domain_name = os.environ["OS_USER_DOMAIN_NAME"],
                region_name = region,
            )

    def all_the_machines(self,
        env_name = str,
    ) -> dict[str, OvhMachine]:
        if hasattr(self, 'machines'):
            return self.machines

        machines = {}
        for region in self.regions:
            items = self.client[region].servers.list()
            for item in items:
                name = item.human_id
                host = item.to_dict()
                if not "metadata" in host:
                    continue
                if not "env" in host["metadata"]:
                    continue
                if host["metadata"]["env"] != env_name:
                    continue
                machines[name] = OvhMachine(
                    backend = self,
                    name = name,
                    data = host,
                )

        self.machines = machines
        return self.machines

def init():
    return OvhBackend()

