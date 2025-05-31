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
                params = []
                if ":" in role:
                    role, txt = role.split(":",2)
                    params = txt.split("+")
                    for param in params:
                        if "=" in param:
                            key, value = param.split("=",2)
                            hostvars[f"{role}_{key}"] = value
                if role not in inventory.inventory:
                    inventory.inventory[role] = {"hosts": []}
                if len(params) > 0:
                    hostvars[f"{role}_params"] = params
                inventory.inventory[role]["hosts"].append(name)

            # Role-specific informations
            if "sql_master" in roles:
                sql_server_id = get_tag(instance, "sql_server_id")
                if sql_server_id == "" or sql_server_id is None:
                    raise Exception(f"Pour les sql_master, il faut un sql_server_id (failed: {name})")
                hostvars["sql_server_id"] = sql_server_id
            if "imap_front" in roles or "imap_store" in roles:
                imap_sql = get_tag(instance, "imap_sql")
                if imap_sql == "" or imap_sql is None:
                    raise Exception(f"Pour les imap_front, il faut un imap_sql (failed: {name})")
                hostvars["imap_sql"] = imap_sql
            if "smtp" in roles or "mx" in roles:
                smtp_sql = get_tag(instance, "smtp_sql")
                if smtp_sql == "" or smtp_sql is None:
                    raise Exception(f"Pour les smtp et les mx, il faut un smtp_sql (failed: {name})")
                hostvars["smtp_sql"] = smtp_sql
            if "api_server" in roles:
                api_sql = get_tag(instance, "api_sql")
                if api_sql == "" or api_sql is None:
                    raise Exception(f"Pour les api_server, il faut un api_sql (failed: {name})")
                hostvars["api_sql"] = api_sql

            # FIXME Pour OX, c'est plus compliqué :)
            ox_sql = get_tag(instance, "ox_sql")
            if ox_sql != "" and ox_sql != None:
                hostvars["ox_sql"] = ox_sql

            if "backup_sql" in roles:
                backup_sql_src = get_tag(instance, "backup_sql_src")
                if backup_sql_src == "" or backup_sql_src is None:
                    raise Exception(f"Pour les backup_sql, il faut un backup_sql_src (failed: {name})")
                hostvars["backup_sql_src"] = backup_sql_src.split(',')

            if "backup_mail" in roles:
                backup_mail_src = get_tag(instance, "backup_mail_src")
                if backup_mail_src == "" or backup_mail_src is None:
                    raise Exception(f"Pour les backup_mail, il faut un backup_mail_src (failed: {name})")
                hostvars["backup_mail_src"] = backup_mail_src.split(',')

            if "kubectl" in roles:
                kubes = get_tag(instance, "kubes")
                if kubes == "" or kubes is None:
                    raise Exception(f"Pour les kubectl, il faut un kubes (failed: {name})")
                hostvars["kubes"] = kubes.split(',')
                kube_apps = get_tag(instance, "kube_apps")
                if kube_apps == "" or kube_apps is None:
                    hostvars["kube_apps"] = []
                else:
                    hostvars["kube_apps"] = kube_apps.split(",")
                for app_name in hostvars["kube_apps"]:
                    hostvars[f"{app_name}_app"] = get_tag(instance, f"{app_name}_app")
                    hostvars[f"{app_name}_kube"] = get_tag(instance, f"{app_name}_kube")

            if "kube" in roles:
               kube_flavor = get_tag(instance, "kube_flavor")
               if kube_flavor not in ["k3s", "rke2"]:
                    raise Exception(f"Pour les kubes, il faut kube_flavor = k3s | rke2 (failed: {name})")
               hostvars["kube_flavor"] = kube_flavor

            if "kube_worker" in roles:
                control_plane = get_tag(instance, "control_plane")
                if control_plane == "" or control_plane is None:
                    raise Exception(f"Pour les kube_worker, il faut un contol_plane (failed: {name})")
                hostvars["control_plane"] = control_plane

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
