#!/usr/bin/env python3

import boto3
import os

from . import base

def get_tag(stuff, tag_name):
    for tag in stuff["Tags"]:
        if tag["Key"] == tag_name:
            return tag["Value"]

def get_tag_as_array(instance, tag):
    value = get_tag(instance,tag)
    if value == "" or value is None:
        return []
    return value.split(",")


class OsVolume(base.Volume):
    def __init__(self,
        machine: "OsMachine",
        backend: "OutscaleBackend",
        device: str,
        mount: str,
    ):
        self.backend = backend
        self.machine = machine
        super().__init__(device = device, mount = mount)

class OsMetadata(base.Metadata):
    def __init__(self,
        machine: "OsMachine",
        data: dict,
    ):
        args = data | {
            "machine": machine
        }
        super().__init__(**args)

class OsMachine(base.Machine):
    def __init__(self,
        backend: "OutscaleBackend",
        instance
    ):
        self.backend = backend
        self.instance = instance
        self.name = self.get_tag("Name")
        self._public_ip = self.get_tag("public_ip")
        self._private_ip = self.instance["PrivateIpAddress"]
        # check for public IP
        is_public = self.get_tag("Is_public")
        if is_public is not None and is_public == "no":
            self._is_public = False
        else:
            self._is_public = True


    def metadata(self) -> OsMetadata:
        if hasattr(self, '_metadata'):
            return self._metadata

        data = {
            "name": self.name,
            "roles": self.get_tag_as_array("Roles"),
            "tech_fqdn": self.get_tag("tech_fqdn"),
            "priv_fqdn": self.get_tag("priv_fqdn"),
            "is_public": self._is_public,
            "public_ip": self._public_ip,
            "private_ip": self._private_ip,
        }
        for role in data["roles"]:
            if role in base.role_specific_tags:
                for tag in base.role_specific_tags[role]:
                    val = self.get_tag(tag)
                    if val == "" or val is None:
                        raise Exception(f"Pour le role '{role}' du serveur '{name}', il faut un '{tag}'")
                    data[tag] = val
            if role in base.role_specific_lists:
                for tag in base.role_specific_lists[role]:
                    val = self.get_tag_as_array(tag)
                    if len(val) == 0:
                        raise Exception(f"Pour le role '{role}' du server '{name}', il faut une liste '{tag}'")
                    data[tag] = val

        if "kubectl" in data["roles"]:
            kube_apps = {}
            for app_name in data["kube_app_names"]:
                kube_apps[app_name] = {
                    "app": self.get_tag(f"{app_name}_app"),
                    "kube": self.get_tag(f"{app_name}_kube"),
                    "params": selg.get_tag(f"{app_name}_paams"), 
                }
            data["kube_apps"] = kube_apps

        if "webfront" in data["roles"]:
            kube_apps = {}
            kube_apps_names = self.get_tag_as_array("kube_apps")
            for kube_app_name in kube_apps_names:
                app = self.get_tag(f"{kube_app_name}_app")
                kube_apps[kube_app_name] = {
                    "access": self.get_tag(f"{kube_app_name}_access"),
                    "source_cidrs": self.get_tag_as_array(f"{kube_app_name}_source_cidrs"),
                    "kube": self.get_tag(f"{kube_app_name}_kube"),
                    "services": self.get_tag_as_array(f"{kube_app_name}_services"),
                    "targets": self.get_tag_as_array(f"{kube_app_name}_targets"),
                    "app": app,
                }
            data["kube_apps"] = kube_apps

        self._metadata = OsMetadata(
            machine = self,
            data = data
        )
        return self._metadata

    def volumes(self) -> list[OsVolume]:
        if hasattr(self, "_volumes"):
            return self._volumes

        volumes = []
        blocks = self.instance["BlockDeviceMappings"]
#        hostvars["block_dev"] = []
        for block in blocks:
            device_name = block["DeviceName"]
            vid = block["Ebs"]["VolumeId"]
            if vid not in self.backend.volume_ids:
                # Si ce n'est pas un volume externe, ça ne nous intéresse pas.
                continue
            mount_point = self.get_tag(f"Mount[{device_name}]")
            volumes.append(OsVolume(
                machine = self,
                backend = self.backend,
                device = device_name,
                mount = mount_point,
            ))
        self._volumes = volumes
        return self._volumes

    def get_tag(self, tag_name):
        return get_tag(self.instance, tag_name)

    def get_tag_as_array(self, tag_name):
        return get_tag_as_array(self.instance, tag_name)

    def is_public(self):
        return self._is_public

    def public_ip(self):
        return self._public_ip

    def private_ip(self):
        return self._private_ip

class OutscaleBackend(base.Backend):
    def __init__(self,
        access_key: str,
        secret_key: str,
        region: str,
    ):
        self.client = boto3.client(
            'ec2',
            aws_access_key_id = access_key,
            aws_secret_access_key = secret_key,
            region_name = region,
            endpoint_url = f"https://fcu.{region}.outscale.com",
        )

    def all_the_machines(self, env_name: str):
        if hasattr(self, 'machines'):
            return self.machines

        filters = [{
            'Name': 'tag:env',
            'Values': [ env_name ],
        }]
        instances = self.client.describe_instances(Filters = filters)
        volumes   = self.client.describe_volumes(Filters = filters)
        volume_ids = {}
        for vol in volumes["Volumes"]:
            vid = vol["VolumeId"]
            volume_ids[vid] = vol
        self.volume_ids = volume_ids
    
        self.machines = {}

        for reservation in instances["Reservations"]:
            for instance in reservation["Instances"]:
                if instance["State"]["Name"] != "running":
                    continue
    
                name = get_tag(instance, "Name")

                self.machines[name] = OsMachine(
                    backend = self,
                    instance = instance,
                )
        return self.machines

def init():
    access_key = os.environ['OUTSCALE_ACCESSKEYID']
    secret_key = os.environ['OUTSCALE_SECRETKEYID']
    region = os.environ['OUTSCALE_REGION']

    return OutscaleBackend(
        access_key = access_key,
        secret_key = secret_key,
        region = region,
    )

