#!/usr/bin/env python3

import boto3
import sys
import os
import json
import hcl
from pprint import pprint


class Inventory():
    def __init__(self):
        self.inventory = {"all": {"hosts": []}}

    def to_json(self):
        return json.dumps(self.inventory)


def is_role_tag(tag):
    return tag["Key"] == "Roles"


def get_tag(stuff, tag_name):
    for tag in stuff["Tags"]:
        if tag["Key"] == tag_name:
            return tag["Value"]


def connection():
    access_key = os.environ['OUTSCALE_ACCESSKEYID']
    secret_key = os.environ['OUTSCALE_SECRETKEYID']
    region = os.environ['OUTSCALE_REGION']

    return boto3.client('ec2',
                        aws_access_key_id=access_key,
                        aws_secret_access_key=secret_key,
                        region_name=region,
                        endpoint_url='https://fcu.{0}.outscale.com'.format(region)
                        )


def get_instances_config(outscale_fcu):
    filters = [{'Name': 'tag:env', 'Values': [os.environ['DIMAIL_ENV']]}]
    volumes = outscale_fcu.describe_volumes(Filters=filters)
    instances = outscale_fcu.describe_instances(Filters=filters)

    return build_inventory(instances, volumes)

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
  "kubectl":      [ "kubes", "kube_apps" ],
}

def build_inventory(instances, volumes):
    inventory = Inventory()
    hosts = []

    inventory.inventory["all"] = {
        "vars": {
#      "hosting": "outscale",
        }
    }

    for group in ["mecol", os.environ["DIMAIL_HOSTING"], os.environ["DIMAIL_ENV"]]:
        inventory.inventory[group] = {"hosts": hosts}

    inventory.inventory["_meta"] = {"hostvars": {}}
    #  pprint(volumes)
    volume_ids = {}
    for vol in volumes["Volumes"]:
        vid = vol["VolumeId"]
        volume_ids[vid] = vol

    for reservation in instances["Reservations"]:
        for instance in reservation["Instances"]:
            if instance["State"]["Name"] != "running":
                continue

            name = get_tag(instance, "Name")
            hosts.append(name)
            hostvars = {
                "private_ip": instance["PrivateIpAddress"],
                "ansible_ssh_host": get_tag(instance, "priv_fqdn"),
                "tech_fqdn": get_tag(instance, "tech_fqdn"),
                "priv_fqdn": get_tag(instance, "priv_fqdn"),
            }
            # populate env and hostname
            hostvars["env"] = get_tag(instance, "env")
            hostvars["hostname"] = name

            # populate roles in inventory
            roles = get_tag(instance, "Roles").split(",")
            for role in roles:
                if role not in inventory.inventory:
                    inventory.inventory[role] = {
                        "hosts": []
                    }
                inventory.inventory[role]["hosts"].append(name)
                if role in role_specific_tags:
                    for tag in role_specific_tags[role]:
                        val = get_tag(instance, tag)
                        if val == "" or val is None:
                            raise Exception(f"Pour le role '{role}' du serveur '{name}', il faut un '{tag}'")
                        hostvars[tag] = val
                if role in role_specific_lists:
                    for tag in role_specific_lists[role]:
                        val = get_tag(instance, tag)
                        if val == "" or val is None:
                            raise Exception(f"Pour le role '{role}' du server '{name}', il faut une liste '{tag}'")
                        hostvars[tag] = val.split(',')

            if "kubectl" in roles:
                for app_name in hostvars["kube_apps"]:
                    hostvars[f"{app_name}_app"] = get_tag(instance, f"{app_name}_app")
                    hostvars[f"{app_name}_kube"] = get_tag(instance, f"{app_name}_kube")

            # check for public IP
            is_public = get_tag(instance, "Is_public")
            if is_public is not None and is_public == "no":
                hostvars["is_public"] = False
            else:
                hostvars["is_public"] = True

            # populate blocks in inventory from tags
            blocks = instance["BlockDeviceMappings"]
            hostvars["block"] = []
            for block in blocks:
                device_name = block["DeviceName"]
                vid = block["Ebs"]["VolumeId"]
                if vid not in volume_ids:
                    continue
                mount_point = get_tag(volume_ids[vid], "mount")

                hostvars["block"].append({
                    "device": device_name,
                    "mount": mount_point,
                })

            if "webfront" in roles:
                ox8_clusters = get_tag(instance, "ox8_clusters")
                if ox8_clusters == "":
                    ox8_clusters = []
                else:
                    ox8_clusters = ox8_clusters.split(',')
                hostvars["ox8_clusters"] = ox8_clusters
                hostvars["ox8_cidrs"] = {}
                for cluster in ox8_clusters:
                    ox8_cidrs = get_tag(instance, f"{cluster}_cidr")
                    if ox8_cidrs == "":
                        ox8_cidrs = []
                    else:
                        ox8_cidrs = ox8_cidrs.split(",")
                    hostvars["ox8_cidrs"][cluster] = ox8_cidrs

            inventory.inventory["_meta"]["hostvars"][name] = hostvars
    return inventory


if __name__ == '__main__':
    DIMAIL_CONFIG_PATH = os.environ['DIMAIL_CONFIG_PATH']
    DIMAIL_ENV = os.environ['DIMAIL_ENV']

    if len(sys.argv) == 1 or sys.argv[1] == '--list':
        outscale_fcu = connection()
        inventory = get_instances_config(outscale_fcu)
        sys.stdout.write(inventory.to_json())
    else:
        sys.stdout.write("{}")
