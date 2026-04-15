import json
import libvirt
import xml.etree

from . import base

class LibvirtVolume(base.Volume):
    pass

class LibvirtMetadata(base.Metadata):
    def __init__(self,
        machine: "LibvirtMachine",
        data: dict,
    ):
        kube_apps = {}
        if "kubectl" in data["roles"]:
            for app in data["kube_app_names"]:
                kube_apps[app] = {
                    "app": data[f"{app}_app"],
                    "kube": data[f"{app}_kube"],
                    "params": data[f"{app}_params"],
                }

        if "webfront" in data["roles"]:
            for app in data["kube_apps"]:
                kube_apps[app] = {
                    "app": app,
                    "access": data[f"{app}_access"],
                    "source_cidrs": data[f"{app}_source_cidrs"],
                    "kube": data[f"{app}_kube"],
                    "services": data[f"{app}_services"],
                    "targets": data[f"{app}_targets"],
                }
        args = data | {
            "machine": machine,
            "hostname": data["Name"],
            "is_public": machine.is_public(),
            "kube_apps": kube_apps,
        }
        super().__init__(**args)

class LibvirtMachine(base.Machine):
    def __init__(self,
        backend: "LibvirtBackend",
        data: dict,
    ):
        self.backend = backend
        self.data = data

    def metadata(self) -> LibvirstMetadata:
        if hasattr(self, "_metadata"):
            return self._metadata

        self._metadata = LibvirtMetadata(
            machine = self,
            data = data,
        )
        return self._metadata

    def volumes(self) -> list[LibvirtVolume]:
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

    def is_public(self) -> bool:
        return self.data["Is_public"] != "no"

    def public_ip(self) -> str | None:
        return self.data["public_ip"]

    def private_ip(self) -> str:
        return self.data["private_ip"]

    def name(self) -> str:
        return self.data["Name"]


class LibvirtBackend(base.Backend):
    def __init__(self,
        url: str,
    ):
        self.url = url

    def all_the_machines(self,
        env_name: str,
    ) -> dict[str, LibvirtMachine]:
        if hasattr(self, "machines"):
            return self.machines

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
            root = xml.etree.ElementTree.fromstring(xml_str)
            metadata = json.loads(root.text)
            metadatas[metadata['Name']] = metadata

        machines = {}
        for name, data in metadatas.items():
            machines[name] = LibvirstMachine(
                backend = self,
                data = data,
            )
        self.machines = machines
        return self.machines
              

def init():
    return LibvirtBackend(
        url = "qemu:///system",
    )



