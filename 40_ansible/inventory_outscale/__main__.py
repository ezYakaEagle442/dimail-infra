#!/usr/bin/env python3

import boto3
import sys
import os
import json
import hcl
from pprint import pprint

global TFVARS_PATH
global TFVARS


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


def read_filters_from_tfvars():
  filters = []
  if "global_tags" in TFVARS:
    for key, value in TFVARS["global_tags"].items():
      filters.append({
        'Name': 'tag:' + key,
        'Values': [value],
      })
  else:
    filters = [{'Name': 'tag:env', 'Values': [os.environ['DIMAIL_ENV']]}]

  return filters


def get_instances_config(outscale_fcu):
  filters = read_filters_from_tfvars()
  volumes = outscale_fcu.describe_volumes(Filters=filters)
  instances = outscale_fcu.describe_instances(Filters=filters)

  return build_inventory(instances, volumes)


def build_inventory(instances, volumes):
  inventory = Inventory()
  hosts = []

  # passing global vars from TFVARS is rather easy… :)
  inventory.inventory["all"] = {
    "vars": {
      "hosting": "outscale",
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
      sql_server_id = get_tag(instance, "sql_server_id")
      if sql_server_id != "" and sql_server_id != None:
        hostvars["sql_server_id"] = sql_server_id

      ox_name = get_tag(instance, "ox_name")
      if ox_name != "" and ox_name != None:
        hostvars["ox_name"] = ox_name

      # populate env and hostname
      hostvars["env"] = get_tag(instance, "env")
      hostvars["hostname"] = name

      # populate roles in inventory
      roles = get_tag(instance, "Roles").split(",")
      for role in roles:
        if role not in inventory.inventory:
          inventory.inventory[role] = {"hosts": []}
        inventory.inventory[role]["hosts"].append(name)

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

      inventory.inventory["_meta"]["hostvars"][name] = hostvars
  inventory.inventory["ox"] = { "hosts" : [] }
  if "ox_imap" in inventory.inventory:
    inventory.inventory["ox"]["hosts"].extend(inventory.inventory["ox_imap"]["hosts"])
  if "ox_oidc" in inventory.inventory:
    inventory.inventory["ox"]["hosts"].extend(inventory.inventory["ox_oidc"]["hosts"])

  return inventory


if __name__ == '__main__':
  DIMAIL_CONFIG_PATH = os.environ['DIMAIL_CONFIG_PATH']
  DIMAIL_ENV = os.environ['DIMAIL_ENV']
  TFVARS_PATH = f'{DIMAIL_CONFIG_PATH}/env-{DIMAIL_ENV}/outscale.tfvars'
  with (open(TFVARS_PATH, 'r') as fp):
    TFVARS = hcl.load(fp)

  if len(sys.argv) == 1 or sys.argv[1] == '--list':
    outscale_fcu = connection()
    inventory = get_instances_config(outscale_fcu)
    sys.stdout.write(inventory.to_json())
  else:
    sys.stdout.write("{}")
