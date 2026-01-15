# inventory_vmware

This script converts vSphere/VM metadata (used by the Terraform/Packer provisioning workflow) into an Ansible dynamic inventory.

Purpose
-------
- Convert VM annotations/custom attributes/tags into hostvars and groups consumed by Ansible.
- Provide a --list JSON output for Ansible and a small CLI for troubleshooting (listing resource pools).

Location
--------
File: [40_ansible/inventory_vmware/__main__.py](40_ansible/inventory_vmware/__main__.py)

Requirements
------------
- Python 3
- Packages: `pyvmomi`, `requests`, and the vSphere Automation SDK for Python (recommended)

Install example:

```bash
python3 -m pip install pyvmomi requests
# vSphere Automation SDK (recommended):
python3 -m pip install --upgrade git+https://github.com/vmware/vsphere-automation-sdk-python.git
```

Usage
-----
Run the script directly to emit the Ansible inventory JSON:

```bash
# Required environment variables must be set before running
export VSPHERE_USER=...
export VSPHERE_PASSWORD=...
export VSPHERE_SERVER=...
export DIMAIL_CONFIG_PATH=...
export DIMAIL_ENV=...
export DIMAIL_HOSTING=...
# Optional: override resource pool
export RESOURCE_POOL=03-Terraform

python3 __main__.py --list
```

Helpful flags
-------------
- `--list` (default) — emit inventory JSON to stdout (Ansible expects this).
- `--list-pools` — print available resource pools (printed to stderr by default in the script).

Important: debug or informational output is written to stderr to avoid breaking the JSON emitted on stdout.

Environment variables used by the script
---------------------------------------
- `VSPHERE_USER` — vSphere username
- `VSPHERE_PASSWORD` — vSphere password
- `VSPHERE_SERVER` — vSphere server/hostname
- `VSPHERE_ALLOW_UNVERIFIED_SSL` — set to `true` to disable SSL verification
- `DIMAIL_CONFIG_PATH` — path used by the project (required)
- `DIMAIL_ENV` — environment name (required)
- `DIMAIL_HOSTING` — hosting identifier (required)
- `RESOURCE_POOL` — optional, resource-pool name to target (defaults to `resource`)
- `VM_FOLDER` — optional, if you modify the script to target a VM folder instead of a resource pool

Script behavior summary
-----------------------
- Connects to vSphere (pyVmomi) to find a resource pool by name (or a folder if changed).
- Iterates VMs in that pool and reads `vm.config.annotation` (expected JSON) to extract hostvars:
  - `ip`, `tech_fqdn`, `priv_fqdn`, `env`, `roles`, and role-specific tags/lists.
- Populates groups for each role and a set of baseline groups (e.g. `mecol`, hosting, env).
- Fetches tags via the vSphere REST API if available (requires the vSphere Automation SDK).

Output format
-------------
The script prints a JSON object compatible with Ansible dynamic inventory `--list` format, with groups at top-level and `_meta.hostvars` containing per-host variables.

Troubleshooting
---------------
- `Expecting value: line 1 column 1` JSON errors — a VM has an empty or invalid `annotation`. The script will skip such VMs if modified accordingly. Ensure VM annotations contain valid JSON.
- `exceptions must derive from BaseException` — ensure the script raises proper exceptions (e.g. `raise Exception("msg")`).
- Ansible fails to parse inventory JSON — ensure the script writes only JSON to stdout; all debug or informational output must go to stderr.
- Missing vSphere REST SDK — tag fetching will warn but script will continue; install the vSphere Automation SDK to enable tag fetching.

Extending the script
--------------------
- To target a VM folder instead of a resource pool, implement a `get_folder()` lookup and pass a `VM_FOLDER` env var.
- To make the resource pool configurable, set `RESOURCE_POOL` in the environment or extend the CLI.

Examples
--------
Emit inventory (used by Ansible via `inventory` setting):

```bash
DIMAIL_CONFIG_PATH=/etc/dimail DIMAIL_ENV=prod DIMAIL_HOSTING=ondc RESOURCE_POOL="03-Terraform" \
  VSPHERE_USER=me VSPHERE_PASSWORD=secret VSPHERE_SERVER=vsphere.example.com \
  python3 __main__.py --list
```

List pools (for finding the correct `RESOURCE_POOL` value):

```bash
python3 __main__.py --list-pools  # prints list to stderr
```

License & Maintainer
--------------------
This README was generated to document the `inventory_vmware` dynamic inventory script. For changes, update the script and README together.
