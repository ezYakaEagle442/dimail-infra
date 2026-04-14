#!/usr/bin/env python3

# pip3 install --upgrade git+https://github.com/vmware/vsphere-automation-sdk-python.git

import json
import os, sys
from pyVim.connect import SmartConnect, Disconnect
from pyVmomi import vim
import ssl

# fetch tags from VM annotations
from com.vmware.vapi.std_client import DynamicID
from vmware.vapi.vsphere.client import create_vsphere_client
import requests
import urllib3
urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)

VSPHERE_USER = os.getenv("VSPHERE_USER")
VSPHERE_PASSWORD = os.getenv("VSPHERE_PASSWORD")
VSPHERE_SERVER = os.getenv("VSPHERE_SERVER")
VSPHERE_ALLOW_UNVERIFIED_SSL = os.getenv("VSPHERE_ALLOW_UNVERIFIED_SSL") == "true"

session = requests.session()
session.verify = False  # or True, depending on your SSL setup

vsphere_client = create_vsphere_client(server=VSPHERE_SERVER, username=VSPHERE_USER, password=VSPHERE_PASSWORD, session=session)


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

VSPHERE_USER = os.getenv("VSPHERE_USER")
VSPHERE_PASSWORD = os.getenv("VSPHERE_PASSWORD")
VSPHERE_SERVER = os.getenv("VSPHERE_SERVER")
VSPHERE_ALLOW_UNVERIFIED_SSL = os.getenv("VSPHERE_ALLOW_UNVERIFIED_SSL") == "true"

if VSPHERE_ALLOW_UNVERIFIED_SSL:
    context = ssl._create_unverified_context()
else:
    context = ssl._create_verified_context()

si = SmartConnect(
    host=VSPHERE_SERVER,
    user=VSPHERE_USER,
    pwd=VSPHERE_PASSWORD,
    sslContext=context
)

content = si.RetrieveContent()

def get_obj(content, vimtype, name):
    container = content.viewManager.CreateContainerView(
        content.rootFolder, vimtype, True)
    for obj in container.view:
        if obj.name == name:
            return obj
    return None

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

    # Load features from authoritative features.yml for mecol group
    import yaml
    features_path = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../../dimail-infra-template/group_vars/mecol/features.yml'))
    with open(features_path, 'r') as f:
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

    # It is possible that some roles are missing, so we create this pre-emptively
    for role in [ "kube", "kube_worker", "kubectl", "solr", "mail_filter" ]:
        inventory.inventory[role] = { "hosts": [] }


    # --- Setup vsphere_client once per inventory build ---
    session = requests.session()
    session.verify = False  # or True, depending on your SSL setup
    try:
        vsphere_client = create_vsphere_client(
            server=VSPHERE_SERVER,
            username=VSPHERE_USER,
            password=VSPHERE_PASSWORD,
            session=session
        )
    except Exception as e:
        print(f"Warning: Could not create vSphere REST client: {e}", file=sys.stderr)
        vsphere_client = None

    for vm in pool.vm:
        name = vm.config.name
        # Try multiple metadata sources for the Terraform-injected JSON:
        # 1) VM annotation (preferred)
        # 2) guestinfo.extraConfig key 'guestinfo.dimail_metadata'
        # 3) custom attribute named 'dimail_metadata'
        description = None
        annotation = getattr(vm.config, 'annotation', None)
        if annotation:
            try:
                description = json.loads(annotation)
            except json.JSONDecodeError:
                print(f"Warning: VM '{name}' has invalid JSON annotation, ignoring annotation.", file=sys.stderr)

        # Try custom attribute 'dimail_metadata' (useful for this stack)
        if description is None:
            try:
                custom_fields_mgr = content.customFieldsManager
                # Map name -> key
                field_defs = {field.name: field.key for field in custom_fields_mgr.field}
                vm_custom_values = {val.key: val.value for val in getattr(vm, 'customValue', [])}
                dimail_key = field_defs.get('dimail_metadata')
                if dimail_key is not None:
                    dimail_attr = vm_custom_values.get(dimail_key)
                    if dimail_attr:
                        description = json.loads(dimail_attr)
                        print(f"Using custom attribute dimail_metadata for VM '{name}'", file=sys.stderr)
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

        # External MX patch flags are passed from Terraform metadata only for API VMs.
        if isinstance(description.get("external_in_mx"), str) and description.get("external_in_mx").strip():
            hostvars["external_in_mx"] = description.get("external_in_mx").strip()
        if isinstance(description.get("external_in_mx_prio"), str) and description.get("external_in_mx_prio").strip():
            hostvars["external_in_mx_prio"] = description.get("external_in_mx_prio").strip()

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
            for app_name in hostvars["kube_app_names"]:
                hostvars[f"{app_name}_app"] = description[f"{app_name}_app"]
                hostvars[f"{app_name}_kube"] = description[f"{app_name}_kube"]

        # TODO: populate storage information
        # outscale way of life below
        # blocks = instance["BlockDeviceMappings"]
        # hostvars["block_dev"] = []
        # for block in blocks:
        #     device_name = block["DeviceName"]
        #     vid = block["Ebs"]["VolumeId"]
        #     if vid not in volume_ids:
        #         # Si ce n'est pas un volume externe, ça ne nous intéresse pas.
        #         continue
        #     mount_point = get_tag(instance, f"Mount[{device_name}]")
        #
        #     hostvars["block_dev"].append({
        #         "device": device_name,
        #         "mount": mount_point,
        #     })

        if "webfront" in description["roles"]:
            kube_apps = {}
            kube_apps_names = description["kube_apps"]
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

        # --- Tag fetching block ---
        tags = []
        if vsphere_client:
            try:
                dynamic_id = DynamicID(type='VirtualMachine', id=vm._moId)
                attached_tag_ids = vsphere_client.tagging.TagAssociation.list_attached_tags(dynamic_id)
                tags = [vsphere_client.tagging.Tag.get(tag_id).name for tag_id in attached_tag_ids]
            except Exception as e:
                print(f"Warning: Could not fetch tags for VM '{name}': {e}", file=sys.stderr)
        else:
            print(f"Warning: vSphere REST client not available, cannot fetch tags for VM '{name}'", file=sys.stderr)
        hostvars["vsphere_tags"] = tags
        print(f"VM '{name}' tags: {tags}", file=sys.stderr)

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

        # Fallback to custom attributes if metadata annotation did not contain values.
        if not hostvars.get("external_in_mx") and isinstance(custom_attrs.get("external_in_mx"), str):
            hostvars["external_in_mx"] = custom_attrs.get("external_in_mx").strip()
        if not hostvars.get("external_in_mx_prio") and isinstance(custom_attrs.get("external_in_mx_prio"), str):
            hostvars["external_in_mx_prio"] = custom_attrs.get("external_in_mx_prio").strip()

        has_external_values = bool(hostvars.get("external_in_mx")) and bool(hostvars.get("external_in_mx_prio"))
        has_external_tags = "external_in_mx_set" in tags and "external_in_mx_prio_set" in tags
        hostvars["external_mx_patch_enabled"] = has_external_values or has_external_tags

        # ------------------------------------------------------------------
        # OPTIONAL: expose the post-deploy marker as a hostvar
        # The project writes a persistent host fact on the VM filesystem
        # (/etc/ansible/facts.d/dimail_custom_post.fact). That file is
        # not directly visible to the vSphere inventory script, but you can
        # surface the same information here by copying it into a vSphere
        # custom attribute or by applying a tag when the `50_ansible_custom`
        # role runs. Below are two optional examples to set a hostvar
        # `custom_post_applied` from either a custom attribute or a tag.
        # Keep these lines commented until you decide to enable this.
        #
        # # Option 1: from vSphere custom attribute named 'dimail_custom_post'
        # marker_val = custom_attrs.get('dimail_custom_post')
        # if marker_val is not None:
        #     # Accept common truthy values (1/true/yes/applied)
        #     hostvars['custom_post_applied'] = str(marker_val).lower() in ['1','true','yes','applied']
        # else:
        #     hostvars['custom_post_applied'] = False
        #
        # # Option 2: from a vSphere tag e.g. 'dimail_custom_post_applied'
        # # hostvars['custom_post_applied'] = 'dimail_custom_post_applied' in tags
        #
        # Note: to populate the custom attribute or tag you must update
        # the VM's vSphere metadata when running `50_ansible_custom` (for
        # example via the vSphere REST API or an external process).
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

    # List resource pools if requested
    if len(sys.argv) > 1 and sys.argv[1] == '--list-pools':
        pools = list_resource_pools(content)
        print("Available resource pools:", pools)
        sys.exit(0)

    if len(sys.argv) == 1 or sys.argv[1] == '--list':
        inventory = build_inventory(resource_pool=RESOURCE_POOL)
        inv_json = inventory.to_json()
        # Also write the same inventory to the generated_inventory folder
        gen_dir = os.path.join(os.path.dirname(__file__), 'generated_inventory')
        try:
            os.makedirs(gen_dir, exist_ok=True)
            # JSON
            gen_path = os.path.join(gen_dir, 'inventory.json')
            with open(gen_path, 'w', encoding='utf-8') as gf:
                gf.write(inv_json)
            if DEBUG_MODE:
                print(f"Wrote inventory to {gen_path}", file=sys.stderr)

            # YAML
            try:
                import yaml
                ypath = os.path.join(gen_dir, 'inventory.yaml')
                with open(ypath, 'w', encoding='utf-8') as yf:
                    # dump the underlying dict (groups + _meta) for readability
                    yaml.safe_dump(inventory.inventory, yf, default_flow_style=False, sort_keys=False)
                if DEBUG_MODE:
                    print(f"Wrote YAML inventory to {ypath}", file=sys.stderr)
            except Exception as e:
                print(f"Warning: Could not write YAML inventory: {e}", file=sys.stderr)

            # INI (flat) - groups and hostvars
            try:
                def _format_val(v):
                    # Scalars: booleans lowercased, numbers and strings as-is
                    if isinstance(v, bool):
                        return 'true' if v else 'false'
                    if isinstance(v, (int, float)):
                        return str(v)
                    if isinstance(v, str):
                        return v
                    # Fallback: JSON encode complex structures
                    return json.dumps(v, ensure_ascii=False)

                ini_lines = []
                for group_name, group_data in inventory.inventory.items():
                    if group_name == '_meta':
                        continue
                    hosts = group_data.get('hosts') or []
                    if hosts:
                        ini_lines.append(f'[{group_name}]')
                        # write unique hosts preserving order
                        seen = set()
                        for h in hosts:
                            if h in seen:
                                continue
                            seen.add(h)
                            ini_lines.append(h)
                        ini_lines.append('')

                    gvars = group_data.get('vars')
                    if gvars:
                        ini_lines.append(f'[{group_name}:vars]')
                        for k, v in gvars.items():
                            ini_lines.append(f"{k}={_format_val(v)}")
                        ini_lines.append('')

                hostvars = inventory.inventory.get('_meta', {}).get('hostvars', {}) or {}
                for hostname, vars in hostvars.items():
                    if not vars:
                        continue
                    ini_lines.append(f'[{hostname}:vars]')
                    for k, v in vars.items():
                        ini_lines.append(f"{k}={_format_val(v)}")
                    ini_lines.append('')

                ini_path = os.path.join(gen_dir, 'inventory.ini')
                with open(ini_path, 'w', encoding='utf-8') as inf:
                    inf.write('\n'.join(ini_lines))
                if DEBUG_MODE:
                    print(f"Wrote INI inventory to {ini_path}", file=sys.stderr)
            except Exception as e:
                print(f"Warning: Could not write INI inventory: {e}", file=sys.stderr)

        except Exception as e:
            print(f"Warning: Could not write generated inventory: {e}", file=sys.stderr)

        sys.stdout.write(inv_json)
    else:
        sys.stdout.write("{}")
