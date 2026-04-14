from . import base

class YamlBackend(base.Backend):
    def __init__(self,
        yaml_inventory: dict,
    ):
        self.inventory = yaml_inventory

    def all_the_machines(self):
        res = {}
        for name, machine in self.inventory.hosts:
            res[name] = Machine(
                volumes = []
            )
        return res

class YamlVolume(base.Volume)
    def __init__(self,
        device = str,
        mount = str,
    ):
        self.device = device
        self.mount = mount

class YamlMachine(base.Machine):
    def __init__(self,
        volumes: list[dict],
    ):
        self._cache = {}
        self._cache["volumes"] = volumes

    def volumes(self):
        res = []
        for vol in self._cache["volumes"]:
            res.append(YamlVolume(
                device = vol["device"],
                mount = vol["mount"],
            ))
        return res

