#!/usr/bin/env python3
"""Generate flattened YAML and Mermaid diagrams from Terraform files.

Usage: python3 generate_from_tf.py [hosts.tf] [volumes.tf] [tfvars]

This is a pragmatic, best-effort parser that extracts server names, sizes,
private IP indices, roles and volumes from Terraform HCL files (text parsing).
If a tfvars file with `networks` and `servers` is present it will compute
DMZ IPs using the `frontend` network and the server's `private_ip_num`.
"""
import sys
from pathlib import Path
import re
import yaml
import ipaddress


SIZE_MAP = {
    'tiny': {'cpu': 1, 'ram_mb': 512},
    'small': {'cpu': 1, 'ram_mb': 1024},
    'normal': {'cpu': 2, 'ram_mb': 2048},
    'big': {'cpu': 2, 'ram_mb': 4096},
    'huge': {'cpu': 2, 'ram_mb': 8192},
}


def read_file(path):
    p = Path(path)
    if not p.exists():
        return None
    return p.read_text(encoding='utf-8')


def find_block(text, start_key):
    """Find top-level block starting at 'start_key' (e.g. 'servers') and
    return the block text including braces.
    """
    m = re.search(rf"\b{re.escape(start_key)}\s*=\s*\{{", text)
    if not m:
        return None
    i = m.end() - 1
    depth = 0
    start = i
    for j in range(i, len(text)):
        ch = text[j]
        if ch == '{':
            depth += 1
        elif ch == '}':
            depth -= 1
            if depth == 0:
                return text[start+1:j]
    return None


def split_top_level_entries(block_text):
    """Split a top-level map block into named entries. Returns dict name->block."""
    res = {}
    i = 0
    n = len(block_text)
    while i < n:
        # skip whitespace/newlines
        if block_text[i].isspace():
            i += 1
            continue
        # match key = {
        m = re.match(r'\s*"?([A-Za-z0-9_\-]+)"?\s*=\s*\{', block_text[i:])
        if not m:
            # skip line
            nxt = block_text.find('\n', i)
            if nxt == -1:
                break
            i = nxt + 1
            continue
        name = m.group(1)
        i += m.end() - 1
        depth = 0
        start = i
        for j in range(i, n):
            ch = block_text[j]
            if ch == '{':
                depth += 1
            elif ch == '}':
                depth -= 1
                if depth == 0:
                    # capture between start+1 .. j-1
                    res[name] = block_text[start+1:j]
                    i = j + 1
                    break
        else:
            break
    return res


def extract_attr_string(block, key):
    m = re.search(rf"\b{re.escape(key)}\s*=\s*\"([^\"]*)\"", block)
    return m.group(1) if m else None


def extract_attr_number(block, key):
    m = re.search(rf"\b{re.escape(key)}\s*=\s*([0-9]+)", block)
    return int(m.group(1)) if m else None
def extract_list(block, key=None):
    """Extract a top-level list from a block. If key is provided, find 'key = [ ... ]'"""
    txt = block
    if key:
        m = re.search(rf"\b{re.escape(key)}\s*=\s*\[", block)
        if not m:
            return None
        i = m.end() - 1
    else:
        i = block.find('[')
        if i == -1:
            return None

    depth = 0
    brace_depth = 0
    start = i
    for j in range(i, len(txt)):
        ch = txt[j]
        if ch == '[':
            depth += 1
        elif ch == ']':
            depth -= 1
            if depth == 0:
                raw = txt[start + 1:j]
                # split items by commas not in quotes
                items = []
                cur = ''
                inq = False
                for ch in raw:
                    if ch == '"':
                        inq = not inq
                        cur += ch
                    elif ch == '{' and not inq:
                        brace_depth += 1
                        cur += ch
                    elif ch == '}' and not inq:
                        brace_depth -= 1
                        cur += ch
                    elif ch == ',' and not inq and brace_depth == 0:
                        v = cur.strip()
                        if v:
                            items.append(v)
                        cur = ''
                    else:
                        cur += ch
                if cur.strip():
                    items.append(cur.strip())
                # clean quotes
                def clean(v):
                    v = v.strip()
                    if v.startswith('"') and v.endswith('"'):
                        return v[1:-1]
                    return v
                return [clean(x) for x in items]
    return None


def parse_hosts_tf(path):
    txt = read_file(path)
    if not txt:
        return {}
    block = find_block(txt, 'servers')
    if not block:
        return {}
    entries = split_top_level_entries(block)
    servers = {}
    for name, body in entries.items():
        size = extract_attr_string(body, 'size') or extract_attr_string(body, 'flavor') or 'normal'
        private_ip_num = extract_attr_number(body, 'private_ip_num')
        roles = extract_list(body, 'roles') or []
        volumes = extract_list(body, 'volumes') or []
        local_volumes = extract_list(body, 'local_volumes') or []
        # normalize numeric strings to ints when possible
        servers[name] = {
            'size': size,
            'private_ip_num': private_ip_num,
            'roles': roles,
            'volumes': volumes,
            'local_volumes': local_volumes,
        }
    return servers


def parse_tfvars(path):
    if not path:
        return {}
    txt = read_file(path)
    if not txt:
        return {}
    networks = {}
    m_net = re.search(r"networks\s*=\s*\{", txt)
    if m_net:
        net_block = find_block(txt, 'networks')
        if net_block:
            nentries = split_top_level_entries(net_block)
            for n, b in nentries.items():
                ipr = extract_attr_string(b, 'ip_range') or extract_attr_string(b, 'cidr')
                if ipr:
                    networks[n] = {'ip_range': ipr}

    # servers block in tfvars may mirror hosts.tf
    servers = {}
    m_srv = re.search(r"servers\s*=\s*\{", txt)
    if m_srv:
        sblock = find_block(txt, 'servers')
        if sblock:
            entries = split_top_level_entries(sblock)
            for name, body in entries.items():
                size = extract_attr_string(body, 'size') or 'normal'
                private_ip_num = extract_attr_number(body, 'private_ip_num')
                roles = extract_list(body, 'roles') or []
                volumes = extract_list(body, 'volumes') or []
                local_volumes = extract_list(body, 'local_volumes') or []
                servers[name] = {
                    'size': size,
                    'private_ip_num': private_ip_num,
                    'roles': roles,
                    'volumes': volumes,
                    'local_volumes': local_volumes,
                }

    # env name
    env_name = None
    m_env = re.search(r"env\s*=\s*\{", txt)
    if m_env:
        eblock = find_block(txt, 'env')
        if eblock:
            mname = re.search(r"name\s*=\s*\"([^\"]+)\"", eblock)
            if mname:
                env_name = mname.group(1)

    volumes_map = {}
    if re.search(r"volumes\s*=\s*\{", txt):
        vblock = find_block(txt, 'volumes')
        if vblock:
            ventries = split_top_level_entries(vblock)
            for vname, vbody in ventries.items():
                size = extract_attr_number(vbody, 'size')
                volumes_map[vname] = {'size_gb': size}
    return {'networks': networks, 'servers': servers, 'env': env_name, 'volumes': volumes_map}


def compute_ip(ip_range, idx):
    try:
        net = ipaddress.ip_network(ip_range)
        if idx is None:
            return ''
        # terraform cidrhost counts from 0; ipaddress supports indexing
        try:
            return str(net[idx])
        except Exception:
            return ''
    except Exception:
        return ''


def sanitize_id(name):
    return re.sub(r'[^A-Za-z0-9_]', '_', name)


def parse_hcl_map(text):
    """Parse a simple HCL map written inline like '{ name = "foo", mount = "/var" }'.
    Returns a dict with keys found (name, device_name, mount, size).
    """
    if not isinstance(text, str):
        return {}
    s = text
    # collapse whitespace
    s = re.sub(r"\s+", ' ', s)
    res = {}
    m = re.search(r'name\s*=\s*"([^\"]+)"', s)
    if m:
        res['name'] = m.group(1)
    m = re.search(r'device_name\s*=\s*"([^\"]+)"', s)
    if m:
        res['device_name'] = m.group(1)
    m = re.search(r'mount\s*=\s*"([^\"]+)"', s)
    if m:
        res['mount'] = m.group(1)
    m = re.search(r'size\s*=\s*([0-9]+)', s)
    if m:
        try:
            res['size'] = int(m.group(1))
        except Exception:
            pass
    return res


def build_yaml(servers, tfvars):
    out = {'servers': {}}
    for name, s in servers.items():
        size = s.get('size', 'normal')
        cpu = SIZE_MAP.get(size, SIZE_MAP['normal'])['cpu']
        ram = SIZE_MAP.get(size, SIZE_MAP['normal'])['ram_mb']
        private_idx = s.get('private_ip_num')
        ip = ''
        private_ips = {}
        if tfvars and 'networks' in tfvars:
            # compute an IP per network using the server's private_ip_num
            for netname, netv in tfvars['networks'].items():
                ipr = netv.get('ip_range')
                private = compute_ip(ipr, private_idx)
                if private:
                    private_ips[netname] = private
            # prefer a 'frontend' network as the public/dmz IP if present
            if 'frontend' in tfvars['networks']:
                ip = private_ips.get('frontend', '')
            else:
                # fallback to any computed ip
                ip = next(iter(private_ips.values()), '')
        # build attached_volumes structured list: pair names and mountpoints when present
        raw_att = list(s.get('volumes', []) or []) + list(s.get('local_volumes', []) or [])
        attached = []
        i = 0
        while i < len(raw_att):
            item = raw_att[i]
            # handle inline map items like '{ name = "foo", mount = "/var" }'
            if isinstance(item, str) and item.strip().startswith('{'):
                parsed = parse_hcl_map(item)
                if parsed.get('name'):
                    attached.append({'name': parsed.get('name'), 'mount': parsed.get('mount')})
                else:
                    attached.append({'name': item, 'mount': None})
                i += 1
                continue
            if isinstance(item, str) and not item.startswith('/'):
                name_or_label = item
                mount = None
                if i + 1 < len(raw_att) and isinstance(raw_att[i+1], str) and raw_att[i+1].startswith('/'):
                    mount = raw_att[i+1]
                    i += 1
                attached.append({'name': name_or_label, 'mount': mount})
            else:
                # standalone mount or unknown
                if isinstance(item, str) and item.startswith('/') and attached:
                    # assign to last
                    attached[-1]['mount'] = item
                else:
                    attached.append({'name': str(item), 'mount': None})
            i += 1

        out['servers'][name] = {
            'cpu': cpu,
            'ram_mb': ram,
            'ip': ip or '',
            'private_ips': private_ips,
            'roles': s.get('roles', []),
            'boot_disk_gb': 20,
            'local_volumes': [],
            'attached_volumes': attached,
            'rules': [],
        }
    return out


def pair_attached_with_vmdk(yaml_data, tfvars):
    env = tfvars.get('env') if tfvars else None
    volumes_map = tfvars.get('volumes', {}) if tfvars else {}
    for name, s in yaml_data.get('servers', {}).items():
        new_att = []
        for idx, a in enumerate(s.get('attached_volumes', []) or []):
            # a may be a dict-like or a raw string; normalize
            if isinstance(a, dict):
                vname = a.get('name')
                mount = a.get('mount')
            else:
                vname = str(a)
                mount = None
            if vname in volumes_map:
                vmdk = f"dimail-volumes-{env}/{vname}.vmdk" if env else f"dimail-volumes/{vname}.vmdk"
                size = volumes_map[vname].get('size_gb')
                new_att.append({'name': vname, 'vmdk_path': vmdk, 'size_gb': size, 'mount': mount, 'unit_number': idx + 1})
            else:
                new_att.append({'name': vname, 'vmdk_path': None, 'size_gb': None, 'mount': mount, 'unit_number': None})
        s['attached_volumes'] = new_att


def build_rules(yaml_data):
    # heuristic rules based on roles
    ip_to_name = {s.get('ip'): n for n, s in yaml_data.get('servers', {}).items() if s.get('ip')}
    # find bastion and monitor
    bastion = next((n for n, s in yaml_data['servers'].items() if 'bastion' in s.get('roles', [])), None)
    monitor = next((n for n, s in yaml_data['servers'].items() if 'monitor' in s.get('roles', [])), None)

    for name, s in yaml_data['servers'].items():
        rules = []
        # SSH from bastion (or everywhere to bastion)
        if bastion and bastion != name:
            b_ip = yaml_data['servers'][bastion].get('ip')
            if b_ip:
                rules.append({'name': 'ssh', 'proto': 'tcp', 'from': [b_ip], 'port': 22})

        # monitor -> node_exporter
        if monitor and monitor != name:
            m_ip = yaml_data['servers'][monitor].get('ip')
            if m_ip:
                rules.append({'name': 'node_exporter', 'proto': 'tcp', 'from': [m_ip], 'port': 9100})

        # internet-facing roles
        if 'webfront' in s.get('roles', []):
            rules.append({'name': 'http', 'proto': 'tcp', 'from': ['0.0.0.0/0'], 'port': 80})
            rules.append({'name': 'https', 'proto': 'tcp', 'from': ['0.0.0.0/0'], 'port': 443})
        if any(r in s.get('roles', []) for r in ('mx', 'smtp')):
            rules.append({'name': 'smtp', 'proto': 'tcp', 'from': ['0.0.0.0/0'], 'port': '25,465,587'})

        # extra heuristics for common services
        # NRPE and nginx_prom from monitor to main/bastion
        if monitor:
            m_ip = yaml_data['servers'][monitor].get('ip')
            if m_ip and name in ('main', 'bastion'):
                rules.append({'name': 'nrpe', 'proto': 'tcp', 'from': [m_ip], 'port': 5666})
                rules.append({'name': 'nginx_prom', 'proto': 'tcp', 'from': [m_ip], 'port': 9080})

        # webfront -> main apps
        if name == 'main':
            wf = next((n for n, v in yaml_data['servers'].items() if 'webfront' in v.get('roles', [])), None)
            if wf:
                wf_ip = yaml_data['servers'][wf].get('ip')
                if wf_ip:
                    rules.append({'name': 'api', 'proto': 'tcp', 'from': [wf_ip], 'port': 8000})
                    rules.append({'name': 'messagerie', 'proto': 'tcp', 'from': [wf_ip], 'port': 8005})
                    rules.append({'name': 'ox_appsuite', 'proto': 'tcp', 'from': [wf_ip], 'port': 8009})

        # MySQL related
        if name == 'mysql-ox':
            main_ip = yaml_data['servers'].get('main', {}).get('ip')
            if main_ip:
                rules.append({'name': 'mysql_ox', 'proto': 'tcp', 'from': [main_ip], 'port': 3306})
            # allow monitor
            if monitor:
                m_ip = yaml_data['servers'][monitor].get('ip')
                if m_ip:
                    rules.append({'name': 'mysql_monitor', 'proto': 'tcp', 'from': [m_ip], 'port': 3306})
            # replicas
            repl_ip = yaml_data['servers'].get('replica-ox', {}).get('ip')
            bkup_ip = yaml_data['servers'].get('backup', {}).get('ip')
            froms = [x for x in (bkup_ip, repl_ip) if x]
            if froms:
                rules.append({'name': 'mysql_replica', 'proto': 'tcp', 'from': froms, 'port': 3306})

        if name == 'mysql-all':
            if monitor:
                m_ip = yaml_data['servers'][monitor].get('ip')
                if m_ip:
                    rules.append({'name': 'mysql_monitor', 'proto': 'tcp', 'from': [m_ip], 'port': 3306})

        # IMAP fronts -> stores pairing by numeric suffix
        if name.startswith('store'):
            # find matching imapNN if exists
            num = name.replace('store', '')
            imap_candidate = f'imap{num}'
            imap_ips = []
            if imap_candidate in yaml_data['servers']:
                ipx = yaml_data['servers'][imap_candidate].get('ip')
                if ipx:
                    imap_ips.append(ipx)
            # also allow monitor for some ports
            if imap_ips:
                rules.append({'name': 'imap', 'proto': 'tcp', 'from': imap_ips, 'port': '143/993'})
                rules.append({'name': 'lmtp', 'proto': 'tcp', 'from': imap_ips, 'port': 25025})
            # rsync from backup
            bkup_ip = yaml_data['servers'].get('backup', {}).get('ip')
            if bkup_ip:
                rules.append({'name': 'rsync', 'proto': 'tcp', 'from': [bkup_ip], 'port': 873})

        # SMTP and filters
        if name.startswith('filter'):
            smtp_ip = yaml_data['servers'].get('smtp', {}).get('ip')
            if smtp_ip:
                rules.append({'name': 'amavis', 'proto': 'tcp', 'from': [smtp_ip], 'port': 10024})
        if name.startswith('mx') or name == 'mx-routing':
            # allow amavis return from filters
            f1 = next((n for n in yaml_data['servers'] if n.startswith('filter')), None)
            f_ips = [yaml_data['servers'][f1].get('ip')] if f1 else []
            f_ips = [x for x in f_ips if x]
            if f_ips:
                rules.append({'name': 'amavis_return', 'proto': 'tcp', 'from': f_ips, 'port': 10025})

        # Solr from stores
        if name.startswith('solr'):
            store_ips = [v.get('ip') for k, v in yaml_data['servers'].items() if 'imap_store' in v.get('roles', [])]
            store_ips = [x for x in store_ips if x]
            for sip in store_ips:
                rules.append({'name': 'solr', 'proto': 'tcp', 'from': [sip], 'port': 8983})

        yaml_data['servers'][name]['rules'] = rules


def write_mermaid_primary(yaml_data, outpath, orientation='LR', theme=None):
    lines = [f"flowchart {orientation}", "  %% Mermaid diagram: VMs, specs, and primary service relations", "  %% Primary architecture diagram"]
    if theme:
        # mermaid init directive to set theme
        lines.insert(0, f'%%{{init: {{"theme":"{theme}"}}}}%%')
    lines.append('  INTERNET([INTERNET])')
    ip_to_name = {s.get('ip'): n for n, s in yaml_data.get('servers', {}).items() if s.get('ip')}

    for name, s in yaml_data.get('servers', {}).items():
        # id: remove non-alphanum to keep IDs compact (bastion, monitor, webfront, main...)
        node_id = re.sub(r'[^A-Za-z0-9]', '', name)
        # build label with HTML line breaks
        roles = ', '.join(s.get('roles', []))
        # display: capitalize or use friendly names for known hosts
        display = name.replace('-', ' ').title()
        if roles:
            # keep main role grouping when present
            if name == 'main':
                display = f"Main ({', '.join(s.get('roles', []))})"
            else:
                display = f"{display} ({roles})"
        specs = f"{s.get('cpu')} CPU / {s.get('ram_mb')}MB"
        ip = s.get('ip') or ''
        # include attached volumes in the label when present
        vols = []
        for av in s.get('attached_volumes', []) or []:
            try:
                vname = av.get('name') if isinstance(av, dict) else str(av)
                vsize = av.get('size_gb') if isinstance(av, dict) else None
                vmnt = av.get('mount') if isinstance(av, dict) else None
            except Exception:
                vname = str(av)
                vsize = None
                vmnt = None
            part = vname or ''
            if vsize:
                part += f" ({vsize}GB)"
            if vmnt:
                part += f" @{vmnt}"
            if part:
                vols.append(part)
        vol_line = f"<br>Volumes: {', '.join(vols)}" if vols else ''
        # include private IPs summary if available
        pips = s.get('private_ips') or {}
        pip_line = ''
        if pips:
            pairs = [f"{k}={v}" for k, v in pips.items()]
            pip_line = f"<br>Private IPs: {', '.join(pairs)}"
        label = f"{display}<br>{specs}<br>{ip}{pip_line}{vol_line}"
        lines.append(f'  {node_id}["{label}"]')

    # Build primary edges from heuristics in rules (internet and key services)
    for tgt, s in yaml_data.get('servers', {}).items():
        tgt_node = re.sub(r'[^A-Za-z0-9]', '', tgt)
        for rule in s.get('rules', []):
            frm_list = rule.get('from', [])
            port = rule.get('port')
            name = rule.get('name')
            for frm in frm_list:
                if frm == '0.0.0.0/0':
                    label = f"{port} {name}" if port else name
                    lines.append(f'  INTERNET -->|{label}| {tgt_node}')
                else:
                    # map IP to node if possible
                    src = ip_to_name.get(frm)
                    if src:
                        src_node = re.sub(r'[^A-Za-z0-9]', '', src)
                        label = f"{port} {name}" if port else name
                        lines.append(f'  {src_node} -->|{label}| {tgt_node}')
    # styling and notes
    lines.append('')
    lines.append('  %% Notes and styles')
    lines.append('  classDef nodeStyle fill:#f4f9ff,stroke:#2b4b6f,stroke-width:1px;')
    # collect IDs for classDef
    ids = [re.sub(r'[^A-Za-z0-9]', '', n) for n in yaml_data.get('servers', {})]
    if ids:
        lines.append('  class ' + ','.join(ids) + ' nodeStyle;')
    Path(outpath).write_text('\n'.join(lines))


def write_mermaid_expanded(yaml_data, outpath, orientation='LR', theme=None):
    lines = [f"flowchart {orientation}", "  %% Expanded Mermaid diagram: exhaustive server-to-server edges from flattened firewall rules", "  %% Expanded architecture diagram"]
    if theme:
        lines.insert(0, f'%%{{init: {{"theme":"{theme}"}}}}%%')
    ip_to_name = {s.get('ip'): n for n, s in yaml_data.get('servers', {}).items() if s.get('ip')}

    for name, s in yaml_data.get('servers', {}).items():
        node = f"node_{sanitize_id(name)}"
        roles = ', '.join(s.get('roles', []))
        display = f"{name}"
        if roles:
            display = f"{display} ({roles})"
        specs = f"{s.get('cpu')} CPU / {s.get('ram_mb')}MB"
        ip = s.get('ip') or ''
        # include attached volumes in expanded labels too
        vols = []
        for av in s.get('attached_volumes', []) or []:
            try:
                vname = av.get('name') if isinstance(av, dict) else str(av)
                vsize = av.get('size_gb') if isinstance(av, dict) else None
                vmnt = av.get('mount') if isinstance(av, dict) else None
            except Exception:
                vname = str(av)
                vsize = None
                vmnt = None
            part = vname or ''
            if vsize:
                part += f" ({vsize}GB)"
            if vmnt:
                part += f" @{vmnt}"
            if part:
                vols.append(part)
        vol_line = f"<br>Volumes: {', '.join(vols)}" if vols else ''
        pips = s.get('private_ips') or {}
        pip_line = ''
        if pips:
            pairs = [f"{k}={v}" for k, v in pips.items()]
            pip_line = f"<br>Private IPs: {', '.join(pairs)}"
        label = f"{display}<br>{specs}<br>{ip}{pip_line}{vol_line}"
        lines.append(f'  {node}["{label}"]')

    # edges: build from rules (exhaustive)
    for tgt, s in yaml_data.get('servers', {}).items():
        tgt_node = f"node_{sanitize_id(tgt)}"
        for rule in s.get('rules', []):
            frm_list = rule.get('from', [])
            port = rule.get('port')
            name = rule.get('name')
            for frm in frm_list:
                if frm == '0.0.0.0/0':
                    label = f"{port} {name}" if port else name
                    lines.append(f'  INTERNET -->|{label}| {tgt_node}')
                else:
                    src = ip_to_name.get(frm)
                    if src:
                        src_node = f"node_{sanitize_id(src)}"
                        label = f"{port} {name}" if port else name
                        lines.append(f'  {src_node} -- "{label}" --> {tgt_node}')

    lines.append('\n')
    Path(outpath).write_text('\n'.join(lines))


def main():
    import argparse

    base = Path(__file__).parent
    parser = argparse.ArgumentParser(description='Generate flattened YAML/JSON and Mermaid diagrams from Terraform HCL/tfvars')
    parser.add_argument('hosts', nargs='?', default=base.parent.parent / '30_vmware' / 'hosts.tf')
    parser.add_argument('volumes', nargs='?', default=base.parent.parent / '30_vmware' / 'volumes.tf')
    parser.add_argument('tfvars', nargs='?', default=None)
    parser.add_argument('--format', choices=['yaml', 'json', 'both'], default='yaml', help='Output format for inventory')
    parser.add_argument('--orientation', choices=['LR', 'TD', 'TB', 'RL'], default='LR', help='Mermaid flowchart orientation')
    parser.add_argument('--theme', choices=['default', 'dark', 'forest', 'neutral'], default=None, help='Mermaid theme')
    args = parser.parse_args()

    hosts = Path(args.hosts)
    volumes = Path(args.volumes)
    tfvars = Path(args.tfvars) if args.tfvars else None

    candidate_tfvars = [
        base.parent.parent.parent / 'dimail-infra-template' / 'env-vspheredev' / 'architecture.tfvars',
        base.parent.parent / '30_vmware' / '..' / 'env-vspheredev' / 'architecture.tfvars',
        base.parent.parent / '30_vmware' / 'architecture.tfvars',
    ]
    if tfvars is None:
        for c in candidate_tfvars:
            if c.exists():
                tfvars = c
                break

    # fallback to repository locations
    if not hosts.exists():
        hosts = (base.parent.parent / '30_vmware' / 'hosts.tf')
    if not volumes.exists():
        volumes = (base.parent.parent / '30_vmware' / 'volumes.tf')
    if not tfvars.exists():
        tfvars = None

    tfvars_data = parse_tfvars(tfvars) if tfvars else {}
    # prefer servers defined in tfvars (the usual location), fall back to hosts.tf
    servers = tfvars_data.get('servers', {}) if tfvars_data.get('servers') else (parse_hosts_tf(hosts) if hosts.exists() else {})

    yaml_data = build_yaml(servers, tfvars_data)
    # enrich attached volumes with vmdk paths when possible
    pair_attached_with_vmdk(yaml_data, tfvars_data)
    # infer firewall rules heuristically based on roles
    build_rules(yaml_data)

    outdir = base
    outdir.mkdir(parents=True, exist_ok=True)
    written = []
    if args.format in ('yaml', 'both'):
        (outdir / 'firewall_flattened.yaml').write_text(yaml.safe_dump(yaml_data, sort_keys=False))
        written.append(outdir / 'firewall_flattened.yaml')
    if args.format in ('json', 'both'):
        import json
        (outdir / 'firewall_flattened.json').write_text(json.dumps(yaml_data, indent=2))
        written.append(outdir / 'firewall_flattened.json')

    write_mermaid_primary(yaml_data, outdir / 'architecture_diagram.mmd', orientation=args.orientation, theme=args.theme)
    write_mermaid_expanded(yaml_data, outdir / 'architecture_diagram_expanded.mmd', orientation=args.orientation, theme=args.theme)
    written.extend([outdir / 'architecture_diagram.mmd', outdir / 'architecture_diagram_expanded.mmd'])

    print('wrote:', ' '.join(str(p) for p in written))


if __name__ == '__main__':
    main()
