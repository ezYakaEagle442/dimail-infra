#!/usr/bin/env python3
"""Convert flattened firewall YAML to a Mermaid `flowchart LR` diagram.

Writes `firewall_diagram.mmd` next to the input YAML file.
Usage: python3 yaml_to_mermaid.py path/to/firewall_flattened.yaml
"""
import sys
from pathlib import Path

try:
  import yaml
except Exception:
  raise SystemExit("Missing dependency: install pyyaml (pip install pyyaml)")

infile = Path(sys.argv[1]) if len(sys.argv) > 1 else Path('30_vmware/generated/firewall_flattened.yaml')
raw = infile.read_text()
# Replace YAML alias patterns like ': *null' with empty lists to avoid ComposerError
raw = raw.replace(': *null', ': []')
data = yaml.safe_load(raw)

out = infile.parent / 'firewall_diagram.mmd'
lines = ['flowchart LR', '  INTERNET([INTERNET])', '']

# emit nodes
if 'vms' in data:
  servers = data.get('vms', [])
elif 'servers' in data:
  servers = data.get('servers', {})
else:
  servers = {}

# build IP -> node mapping
ip_to_node = {}
for key, vm in (servers.items() if isinstance(servers, dict) else enumerate(servers)):
  # vm can be a dict; key is server name when dict
  if isinstance(servers, dict):
    name = key
    info = vm
  else:
    info = vm
    name = info.get('name', f'server_{key}')
  cpu = info.get('cpu', '')
  ram = info.get('ram_mb', info.get('ram', ''))
  ip = str(info.get('ip', ''))
  label = f"{name}<br>{cpu} CPU / {ram}MB<br>{ip}"
  node = ''.join(c if c.isalnum() else '_' for c in name)
  lines.append(f'  {node}["{label}"]')
  if ip and ip != '':
    ip_to_node[ip] = node

lines.append('')

# If rules are per-server under servers[...].rules, flatten them
rules = data.get('rules', [])
if not rules and isinstance(servers, dict):
  # collect per-server rules
  for srv_name, srv in servers.items():
    for r in srv.get('rules', []) or []:
      srcs = r.get('from', [])
      if srcs is None:
        srcs = []
      for s in srcs:
        s_str = str(s)
        if s_str == '0.0.0.0/0':
          src_node = 'INTERNET'
        elif s_str in ip_to_node:
          src_node = ip_to_node[s_str]
        else:
          src_node = ''.join(c if c.isalnum() else '_' for c in s_str)
          # emit a node for unknown source IPs (only once)
          lines.append(f'  {src_node}["{s_str}"]')
        dst_node = ''.join(c if c.isalnum() else '_' for c in srv_name)
        port_label = str(r.get('port', '')).replace('->', 'to').replace('(', '').replace(')', '')
        if port_label:
          lines.append(f'  {src_node} -->|{port_label}| {dst_node}')
        else:
          lines.append(f'  {src_node} --> {dst_node}')
else:
  for r in rules:
    src_name = r.get('src')
    dst_name = r.get('dst')
    if not src_name or not dst_name:
      continue
    src = ''.join(c if c.isalnum() else '_' for c in src_name)
    dst = ''.join(c if c.isalnum() else '_' for c in dst_name)
    port = r.get('port', '')
    port_label = str(port).replace('->', 'to').replace('(', '').replace(')', '')
    if port_label:
      lines.append(f'  {src} -->|{port_label}| {dst}')
    else:
      lines.append(f'  {src} --> {dst}')
  name = vm.get('name') or vm.get('id') or 'unknown'
  cpu = vm.get('cpu', '')
  ram = vm.get('ram', '')
  ip = vm.get('ip', '')
  label = f"{name}<br>{cpu} CPU / {ram}MB<br>{ip}"
  # sanitize node id: replace non-alnum with _ (keep it a valid identifier)
  node = ''.join(c if c.isalnum() else '_' for c in name)
  lines.append(f'  {node}["{label}"]')

lines.append('')

# emit edges from rules
for r in data.get('rules', []):
  src_name = r.get('src')
  dst_name = r.get('dst')
  if not src_name or not dst_name:
    continue
  src = ''.join(c if c.isalnum() else '_' for c in src_name)
  dst = ''.join(c if c.isalnum() else '_' for c in dst_name)
  port = r.get('port', '')
  # normalize label to avoid problematic characters
  port_label = str(port).replace('->', 'to').replace('(', '').replace(')', '')
  lines.append(f'  {src} -->|{port_label}| {dst}')

out.write_text('\n'.join(lines))
print('wrote', out)
