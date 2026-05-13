#!/usr/bin/env python3

# Reads inventory metadata from a single vSphere custom attribute named
# `dimail_metadata` (Terraform writes the JSON payload there). Annotation
# (notes) and tags are no longer consulted; the REST `vsphere_client` /
# `requests` setup that previously fetched tags has been removed accordingly.

import atexit
import json
import os, sys
from pyVim.connect import SmartConnect, Disconnect
from pyVmomi import vim
import ssl

VSPHERE_USER = os.getenv("VSPHERE_USER")
VSPHERE_PASSWORD = os.getenv("VSPHERE_PASSWORD")
VSPHERE_SERVER = os.getenv("VSPHERE_SERVER")
VSPHERE_ALLOW_UNVERIFIED_SSL = os.getenv("VSPHERE_ALLOW_UNVERIFIED_SSL") == "true"


# tags associations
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

class Inventory():
    def __init__(self):
        self.inventory =  {"all": {"hosts": []}, "_meta": {"hostvars": {}}}

    def to_json(self):
        return json.dumps(self.inventory)

    def to_yaml(self):
        import yaml
        return yaml.safe_dump(self.inventory, sort_keys=False, default_flow_style=False)

    def to_ini(self):
        # Convert the Ansible dynamic-inventory dict to classic INI format:
        #   [group]
        #   host[ ansible_ssh_host=...]
        #   [group:vars]
        #   key=value
        meta_hostvars = self.inventory.get("_meta", {}).get("hostvars", {})
        out = []
        for group, body in self.inventory.items():
            if group == "_meta":
                continue
            if not isinstance(body, dict):
                continue
            hosts = body.get("hosts", []) or []
            gvars = body.get("vars", {}) or {}
            if hosts:
                out.append(f"[{group}]")
                for h in hosts:
                    hv = meta_hostvars.get(h, {})
                    ssh = hv.get("ansible_ssh_host")
                    suffix = f" ansible_ssh_host={ssh}" if ssh else ""
                    out.append(f"{h}{suffix}")
                out.append("")
            if gvars:
                out.append(f"[{group}:vars]")
                for k, v in gvars.items():
                    if isinstance(v, bool):
                        v = str(v).lower()
                    elif isinstance(v, (list, dict)):
                        v = json.dumps(v)
                    out.append(f"{k}={v}")
                out.append("")
        return "\n".join(out) + "\n"

si = None
content = None


def _disconnect_si():
    if si is not None:
        try:
            Disconnect(si)
        except Exception:
            pass


def connect_vcenter():
    global si, content
    if not VSPHERE_SERVER:
        print("Error: VSPHERE_SERVER env var is not set.", file=sys.stderr)
        sys.exit(1)
    ctx = ssl._create_unverified_context() if VSPHERE_ALLOW_UNVERIFIED_SSL \
        else ssl._create_verified_context()
    si = SmartConnect(
        host=VSPHERE_SERVER,
        user=VSPHERE_USER,
        pwd=VSPHERE_PASSWORD,
        sslContext=ctx,
    )
    atexit.register(_disconnect_si)
    content = si.RetrieveContent()

def get_obj(content, vimtype, name):
    container = content.viewManager.CreateContainerView(
        content.rootFolder, vimtype, True)
    for obj in container.view:
        if obj.name == name:
            return obj
    return None

def build_inventory(resource_pool="resource"):
    inventory = Inventory()
    hosts = []
    # Print the resource pool name being targeted
    pool_name = resource_pool
    print(f"Trying to use resource pool: '{pool_name}'", file=sys.stderr)
    pool = get_obj(content, [vim.ResourcePool], pool_name)

    if pool is None:
        print("Available resource pools:", list_resource_pools(content), file=sys.stderr)
        raise Exception("Resource pool introuvable")

    # Load features from authoritative features.yml for mecol group.
    # Search order: FEATURES_YAML env var → BUNDLE_DATA/features.yml →
    # repo-relative fallback. Fails gracefully with empty features so the
    # bundle can run without the file present on the airgapped machine.
    import yaml

    def _find_features_yaml():
        v = os.getenv("FEATURES_YAML")
        if v and os.path.isfile(v):
            return v
        bd = os.getenv("BUNDLE_DATA")
        if bd:
            candidate = os.path.join(bd, "features.yml")
            if os.path.isfile(candidate):
                return candidate
        repo_rel = os.path.abspath(os.path.join(
            os.path.dirname(__file__),
            "../../../dimail-infra-template/group_vars/mecol/features.yml",
        ))
        if os.path.isfile(repo_rel):
            return repo_rel
        return None

    _features_path = _find_features_yaml()
    if _features_path is None:
        print("Warning: features.yml not found (set FEATURES_YAML or BUNDLE_DATA). Features will be empty.", file=sys.stderr)
        features_data = {"features": {}}
    else:
        with open(_features_path, "r") as f:
            features_data = yaml.safe_load(f)

    for group in ["mecol", os.environ["DIMAIL_HOSTING"], os.environ["DIMAIL_ENV"]]:
        inventory.inventory[group] = {"hosts": hosts}
        if group == "mecol":
            # Inject features as group var (flatten one level)
            inventory.inventory[group]["vars"] = features_data["features"]

    # After all hostvars are built, inject features as hostvar for all mecol hosts
    mecol_hosts = inventory.inventory.get("mecol", {}).get("hosts", [])
    for host in mecol_hosts:
        if host not in inventory.inventory["_meta"]["hostvars"]:
            inventory.inventory["_meta"]["hostvars"][host] = {}
        inventory.inventory["_meta"]["hostvars"][host]["features"] = features_data["features"]

    for vm in pool.vm:
        name = vm.config.name
        # Metadata source order:
        # 1) Custom attribute `dimail_metadata` (Terraform-managed, primary)
        # 2) `guestinfo.dimail_metadata` in extraConfig (defensive fallback for
        #    setups that inject the JSON via vApp/guestinfo instead of CA)
        # Annotation/notes are no longer consulted.
        description = None
        try:
            custom_fields_mgr = content.customFieldsManager
            field_defs = {field.name: field.key for field in custom_fields_mgr.field}
            vm_custom_values = {val.key: val.value for val in getattr(vm, 'customValue', [])}
            dimail_key = field_defs.get('dimail_metadata')
            if dimail_key is not None:
                dimail_attr = vm_custom_values.get(dimail_key)
                if dimail_attr:
                    try:
                        description = json.loads(dimail_attr)
                    except json.JSONDecodeError:
                        print(f"Warning: VM '{name}' has invalid JSON in dimail_metadata custom attribute.", file=sys.stderr)
        except Exception as e:
            print(f"Warning: could not read custom attribute for VM '{name}': {e}", file=sys.stderr)

        # Try guestinfo/extraConfig if still no valid metadata
        if description is None:
            try:
                extra_cfg = getattr(vm.config, 'extraConfig', []) or []
                extra = {e.key: e.value for e in extra_cfg}
                guestinfo_json = extra.get('guestinfo.dimail_metadata')
                if guestinfo_json:
                    description = json.loads(guestinfo_json)
                    print(f"Using guestinfo.dimail_metadata for VM '{name}'", file=sys.stderr)
            except Exception as e:
                print(f"Warning: could not read guestinfo for VM '{name}': {e}", file=sys.stderr)

        if description is None:
            print(f"Warning: VM '{name}' has no usable metadata, skipping.", file=sys.stderr)
            continue

        # Continue building hostvars for this VM (annotation already parsed into `description`)
        # Prefer explicit private/public fields if present in the VM metadata.
        # If the guest OS reports an IP address (VMware tools), prefer that
        # as the private address so Ansible will connect to the guest's
        # internal interface when available.
        guest_ip = None
        try:
            guest = getattr(vm, 'guest', None)
            # Prefer RFC1918 addresses reported on guest NICs (vm.guest.net)
            if guest is not None:
                nets = getattr(guest, 'net', []) or []
                private_candidates = []
                for net in nets:
                    for ip in getattr(net, 'ipAddress', []) or []:
                        if not ip or ':' in ip:
                            # skip empty values and IPv6 addresses
                            continue
                        parts = ip.split('.')
                        if len(parts) != 4:
                            continue
                        try:
                            a, b, c, d = map(int, parts)
                        except Exception:
                            continue
                        # RFC1918 ranges
                        if a == 10 or (a == 172 and 16 <= b <= 31) or (a == 192 and b == 168):
                            private_candidates.append(ip)
                if private_candidates:
                    guest_ip = private_candidates[0]
                else:
                    guest_ip = getattr(guest, 'ipAddress', None)
        except Exception:
            guest_ip = None

        private_ip = description.get('private_ip') or guest_ip or description.get('ip')
        public_ip = description.get('public_ip') or description.get('ip')
        hostvars = {
            "private_ip": private_ip,
            "public_ip": public_ip,
            # Use the private IP for SSH by default when available.
            #"ansible_ssh_host": private_ip or public_ip, # this requires jump host via ip, the one bellow uses a domain jump host config
            "ansible_ssh_host": description.get('priv_fqdn'),
            "tech_fqdn": description.get('tech_fqdn'),
            "priv_fqdn": description.get('priv_fqdn'),
            "env": description.get('env'),
            "hostname": name,
        }

        # If the VM annotation contains `block_dev` metadata (injected by Terraform),
        # normalize entries and expose them in hostvars so Ansible roles can consume them.
        # Expected format: list of {name, vmdk_path, vmdk_id, datastore, controller, unit_number, mount}
        normalized = []
        if isinstance(description.get('block_dev'), list):
            for att in description.get('block_dev'):
                try:
                    # defensively extract keys; allow missing `mount`
                    device_name = att.get('name') if isinstance(att, dict) else None
                    vmdk_path = att.get('vmdk_path') if isinstance(att, dict) else None
                    vmdk_id = att.get('vmdk_id') if isinstance(att, dict) else None
                    datastore = att.get('datastore') if isinstance(att, dict) else None
                    controller = att.get('controller') if isinstance(att, dict) else None
                    unit_number = att.get('unit_number') if isinstance(att, dict) else None
                    mount = att.get('mount') if isinstance(att, dict) else None
                    normalized.append({
                        'name': device_name,
                        'vmdk_path': vmdk_path,
                        'vmdk_id': vmdk_id,
                        'datastore': datastore,
                        'controller': controller,
                        'unit_number': unit_number,
                        'mount': mount,
                    })
                except Exception:
                    continue
        hostvars['block_dev'] = normalized

        # Populate roles in inventory
        for role in description["roles"]:
            if role not in inventory.inventory:
                inventory.inventory[role] = {
                    "hosts": []
                }
            inventory.inventory[role]["hosts"].append(name)
            if role in role_specific_tags:
                for tag in role_specific_tags[role]:
                    val = description.get(tag)
                    if val == "" or val is None:
                        raise Exception(f"Pour le role '{role}' du serveur '{name}', il faut un '{tag}'")
                    hostvars[tag] = val
            if role in role_specific_lists:
                for tag in role_specific_lists[role]:
                    val = description[tag]
                    if len(val) == 0:
                        raise Exception(f"Pour le role '{role}' du server '{name}', il faut une liste '{tag}'")
                    hostvars[tag] = val
        inventory.inventory["_meta"]["hostvars"][name] = hostvars

        if "kubectl" in description["roles"]:
            # Keep per-app kube metadata under a nested dict to avoid
            # creating invalid variable names like 'ox-8_kube'.
            # Consumers can still access this as hostvars['kube_apps_meta'][app_name].
            hostvars.setdefault('kube_apps_meta', {})
            for app_name in hostvars.get("kube_app_names", []):
                host_meta = {
                    'app': description.get(f"{app_name}_app"),
                    'kube': description.get(f"{app_name}_kube"),
                }
                hostvars['kube_apps_meta'][app_name] = host_meta

        storage = []
        for att in hostvars.get('block_dev', []):
            if not isinstance(att, dict):
                continue
            by_path_suffix = by_path_suffix_for_attachment(att)
            storage.append({
                "name": att.get("name"),
                "mount": att.get("mount"),
                "unit_number": att.get("unit_number"),
                "by_path_suffix": by_path_suffix,
                "by_path_glob": f"/dev/disk/by-path/*{by_path_suffix}",
            })
        hostvars["storage"] = storage

        if "webfront" in description["roles"]:
            kube_apps = {}
            # Patch A2 (#5): defensive — webfront server with no kube_apps
            # in metadata no longer raises KeyError. Empty list short-circuits
            # the loop and `hostvars["kube_apps"]` becomes `{}`.
            kube_apps_names = description.get("kube_apps", []) or []
            for kube_app_name in kube_apps_names:
                app = description[f"{kube_app_name}_app"]
                kube_apps[kube_app_name] = {
                    "access": description[f"{kube_app_name}_access"],
                    "source_cidrs": description[f"{kube_app_name}_source_cidrs"],
                    "kube": description[f"{kube_app_name}_kube"],
                    "services": description[f"{kube_app_name}_services"],
                    "targets": description[f"{kube_app_name}_targets"],
                    "app": app,
                }
            hostvars["kube_apps"] = kube_apps

        # check for public IP
        is_public =  description["Is_public"]
        if is_public is not None and is_public == "no":
            hostvars["is_public"] = False
        else:
            hostvars["is_public"] = True

        # --- Custom attributes block ---
        custom_attrs = {}
        try:
            custom_fields_mgr = content.customFieldsManager
            field_defs = {field.key: field.name for field in custom_fields_mgr.field}
            # Build a dict of key -> value for this VM
            vm_custom_values = {val.key: val.value for val in vm.customValue}
            custom_attrs = {}
            for key, attr_name in field_defs.items():
                custom_attrs[attr_name] = vm_custom_values.get(key, None)
        except Exception as e:
            print(f"Warning: Could not fetch custom attributes for VM '{name}': {e}", file=sys.stderr)
        hostvars["vsphere_custom_attributes"] = custom_attrs
        print(f"VM '{name}' custom attributes: {custom_attrs}", file=sys.stderr)

        # ------------------------------------------------------------------
        # OPTIONAL: expose the post-deploy marker as a hostvar via the
        # custom attribute `dimail_custom_post`. Populate that CA from the
        # `50_ansible_custom` role (vSphere REST API or govc) when you want
        # the inventory to surface deployment progress.
        #
        # marker_val = custom_attrs.get('dimail_custom_post')
        # hostvars['custom_post_applied'] = (
        #     str(marker_val).lower() in ['1', 'true', 'yes', 'applied']
        #     if marker_val is not None else False
        # )
        # ------------------------------------------------------------------

    return inventory


def by_path_suffix_for_attachment(att: dict) -> str:
    """Return a canonical by-path suffix for a SCSI attachment.

    This produces the common `scsi-0:0:<unit>:0` suffix used in
    `/dev/disk/by-path/*-scsi-0:0:<unit>:0` on Linux guests. It's
    intentionally conservative — guests should resolve their own exact
    by-path entries because PCI addresses differ between kernels.
    """
    try:
        unit = int(att.get('unit_number', 0))
    except Exception:
        unit = 0
    # controller is currently unused in the suffix generation but kept for future use
    return f"scsi-0:0:{unit}:0"

def list_resource_pools(content):
    pools = []
    container = content.viewManager.CreateContainerView(content.rootFolder, [vim.ResourcePool], True)
    for obj in container.view:
        pools.append(obj.name)
    return pools

if __name__ == '__main__':
    connect_vcenter()

    if len(sys.argv) > 1 and sys.argv[1] == '--list-pools':
        pools = list_resource_pools(content)
        print("Available resource pools:", pools)
        sys.exit(0)

    DIMAIL_CONFIG_PATH = os.environ['DIMAIL_CONFIG_PATH']
    DIMAIL_ENV = os.environ['DIMAIL_ENV']
    DIMAIL_HOSTING = os.environ['DIMAIL_HOSTING']
    RESOURCE_POOL = os.environ.get('RESOURCE_POOL', 'resource')

    # Optional debug output: Print environment variables only when --debug provided
    DEBUG_MODE = '--debug' in sys.argv
    if DEBUG_MODE:
        # Print all relevant environment variables at the start
        print("=== Environment Variables Used ===", file=sys.stderr)
        print("VSPHERE_USER:", VSPHERE_USER, file=sys.stderr)
        print("VSPHERE_PASSWORD:", "******" if VSPHERE_PASSWORD else None, file=sys.stderr)
        print("VSPHERE_SERVER:", VSPHERE_SERVER, file=sys.stderr)
        print("VSPHERE_ALLOW_UNVERIFIED_SSL:", VSPHERE_ALLOW_UNVERIFIED_SSL, file=sys.stderr)
        print("DIMAIL_CONFIG_PATH:", DIMAIL_CONFIG_PATH, file=sys.stderr)
        print("DIMAIL_ENV:", DIMAIL_ENV, file=sys.stderr)
        print("DIMAIL_HOSTING:", DIMAIL_HOSTING, file=sys.stderr)
        print("RESOURCE_POOL:", RESOURCE_POOL, file=sys.stderr)
        print("==================================", file=sys.stderr)

        # Print all environment variables (masking sensitive ones)
        print("=== Full os.environ ===", file=sys.stderr)
        for key, value in os.environ.items():
            if "PASS" in key or "SECRET" in key:
                value = "******"
            print(f"{key}: {value}", file=sys.stderr)
        print("=======================", file=sys.stderr)

    # `--write-all` writes JSON + YAML + INI to OUTPUT_DIR and still emits JSON
    # to stdout so Ansible dynamic-inventory contracts keep working.
    # Optional: `--output-dir=PATH` to override target directory.
    WRITE_ALL = '--write-all' in sys.argv
    OUTPUT_DIR = next(
        (a.split('=', 1)[1] for a in sys.argv if a.startswith('--output-dir=')),
        os.path.join(os.path.dirname(os.path.abspath(__file__)), 'generated_inventory'),
    )

    if len(sys.argv) == 1 or '--list' in sys.argv or WRITE_ALL:
        inventory = build_inventory(resource_pool=RESOURCE_POOL)

        if WRITE_ALL:
            os.makedirs(OUTPUT_DIR, exist_ok=True)
            json_path = os.path.join(OUTPUT_DIR, 'inventory.json')
            yaml_path = os.path.join(OUTPUT_DIR, 'inventory.yaml')
            ini_path  = os.path.join(OUTPUT_DIR, 'inventory.ini')
            with open(json_path, 'w') as f:
                f.write(json.dumps(inventory.inventory, indent=2, sort_keys=True))
            with open(yaml_path, 'w') as f:
                f.write(inventory.to_yaml())
            with open(ini_path, 'w') as f:
                f.write(inventory.to_ini())
            print(f"Wrote: {json_path}", file=sys.stderr)
            print(f"Wrote: {yaml_path}", file=sys.stderr)
            print(f"Wrote: {ini_path}",  file=sys.stderr)

        sys.stdout.write(inventory.to_json())
    else:
        sys.stdout.write("{}")
