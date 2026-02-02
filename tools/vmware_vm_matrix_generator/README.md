**Overview**
- **What:** Small exporter that parses Terraform HCL/tfvars from the `30_vmware` module and generates a flattened VM+firewall YAML and Mermaid diagrams.
- **Why:** Produce a reproducible, human-readable inventory and visual architecture from Terraform inputs for review and documentation.

**Files**
- **Generator:** `generate_from_tf.py` — parses `hosts.tf` and candidate `architecture.tfvars` and emits:
  - `firewall_flattened.yaml` — flattened servers, attached volumes, and inferred firewall rules.
  - `architecture_diagram.mmd` — primary Mermaid diagram (LR orientation) showing internet-facing and key service relations.
  - `architecture_diagram_expanded.mmd` — expanded Mermaid diagram with exhaustive server-to-server edges derived from rules.
- **Converter (alternative):** `yaml_to_mermaid.py` — converts an existing `firewall_flattened.yaml` into `firewall_diagram.mmd`.

**Quick usage**
1. From the repo root (assumes Python 3 is available):

```bash
# run the TF-based generator (auto-detects common tfvars locations)
python3 tools/vmware_vm_matrix_generator/generate_from_tf.py

# or explicitly point to files
python3 tools/vmware_vm_matrix_generator/generate_from_tf.py \
  30_vmware/hosts.tf 30_vmware/volumes.tf tools/vmware_vm_matrix_generator/example_architecture.tfvars
```

2. Convert existing YAML to a diagram (alternate):

```bash
python3 tools/vmware_vm_matrix_generator/yaml_to_mermaid.py \
  tools/vmware_vm_matrix_generator/firewall_flattened.yaml
```

3. Render Mermaid to SVG (optional — requires mermaid-cli or a viewer):

```bash
# using npx mermaid-cli (node required)
npx @mermaid-js/mermaid-cli -i tools/vmware_vm_matrix_generator/architecture_diagram.mmd -o architecture_diagram.svg
```

**CLI flags **
- `--format`: `yaml` (default), `json`, or `both`. Controls whether `firewall_flattened.yaml` and/or `firewall_flattened.json` are written.
- `--orientation`: Mermaid flowchart orientation. Choices: `LR` (default), `TD`, `TB`, `RL`.
- `--theme`: Mermaid theme. Choices: `default`, `dark`, `forest`, `neutral`.

Example runs:

```bash
# default (YAML only, LR orientation)
python3 tools/vmware_vm_matrix_generator/generate_from_tf.py

# write YAML and JSON, top-down orientation and dark theme
python3 tools/vmware_vm_matrix_generator/generate_from_tf.py --format both --orientation TD --theme dark

# point to explicit tfvars file (positional arg 3). You can omit hosts/volumes to use defaults.
python3 tools/vmware_vm_matrix_generator/generate_from_tf.py \
  30_vmware/hosts.tf 30_vmware/volumes.tf tools/vmware_vm_matrix_generator/example_architecture.tfvars --format both
```

**Inventory structure notes**
- `firewall_flattened.yaml` layout: top-level key `servers` with each host containing:
  - `cpu`, `ram_mb`, `ip` (preferred DMZ/frontend IP), and `private_ips` (map of network name -> IP).
  - `attached_volumes`: list of dicts with keys: `name`, `vmdk_path` (if known), `size_gb` (if known), `mount`, and `unit_number` (when paired).
  - `rules`: heuristic firewall rules inferred from `roles` (used to generate diagram edges).

**Dependencies**
- Python 3.8+ and `PyYAML` (the scripts use the `yaml` module). Install with:

```bash
python3 -m pip install pyyaml
```

**Troubleshooting**
- If `firewall_flattened.yaml` is empty (`{}`), ensure the provided tfvars file defines a `servers` map and/or that `hosts.tf` contains a `servers` block. The generator prefers `servers` in the tfvars file.
- To get more visibility, run the generator from the `tools/vmware_vm_matrix_generator` folder and pass an explicit tfvars path as the third positional argument.
