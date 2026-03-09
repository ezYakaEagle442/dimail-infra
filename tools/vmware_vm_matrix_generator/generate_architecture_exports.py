#!/usr/bin/env python3
"""Generate architecture exports (flattened YAML and two Mermaid diagrams).

Reads a flattened firewall YAML (default ../generated/firewall_flattened.yaml)
and writes these files into the current folder:
- firewall_flattened.yaml (copied/formatted)
- architecture_diagram.mmd (primary simplified diagram)
- architecture_diagram_expanded.mmd (exhaustive server-to-server edges)

Usage: python3 generate_architecture_exports.py [input_yaml]
"""
from pathlib import Path
import sys
import yaml


def node_id(name):
    return ''.join(c if c.isalnum() else '_' for c in name)


def build_nodes(servers):
    nodes = []
    ip_to_node = {}
    for name, info in servers.items():
        cpu = info.get('cpu', '')
        ram = info.get('ram_mb', info.get('ram', ''))
        ip = info.get('ip', '')
        nid = node_id(name)
        label = f'{name}<br>{cpu} CPU / {ram}MB<br>{ip}'
        nodes.append((nid, label))
        if ip:
            ip_to_node[str(ip)] = nid
    return nodes, ip_to_node


def write_expanded(path, servers, nodes, ip_to_node):
    lines = ["%% Expanded Mermaid diagram: exhaustive server-to-server edges from flattened firewall rules",
             f"%% File: {path.name}",
             "flowchart LR",
             "  INTERNET([INTERNET])",
             ""]

    for nid, label in nodes:
        lines.append(f'  {nid}["{label}"]')
    lines.append('')

    # Emit edges: for each server, for each rule, for each source in 'from'
    for srv_name, srv in servers.items():
        dst = node_id(srv_name)
        for r in (srv.get('rules') or []):
            srcs = r.get('from') or []
            for s in srcs:
                s_str = str(s)
                if s_str == '0.0.0.0/0':
                    src_node = 'INTERNET'
                elif s_str in ip_to_node:
                    src_node = ip_to_node[s_str]
                else:
                    src_node = node_id(s_str)
                    lines.append(f'  {src_node}["{s_str}"]')
                port = str(r.get('port', '')).replace('->', 'to').replace('(', '').replace(')', '')
                if port:
                    lines.append(f'  {src_node} -->|{port}| {dst}')
                else:
                    lines.append(f'  {src_node} --> {dst}')

    lines.append('')
    lines.append("  classDef nodeStyle fill:#f4f9ff,stroke:#2b4b6f,stroke-width:1px;")
    all_nodes = ','.join([n for n, _ in nodes] + ['INTERNET'])
    lines.append(f'  class {all_nodes} nodeStyle;')

    (path / 'architecture_diagram_expanded.mmd').write_text('\n'.join(lines))


def write_primary(path, servers, nodes, ip_to_node):
    # Heuristics to include only primary service relations
    lines = ["%% Mermaid diagram: VMs, specs, and primary service relations",
             f"%% File: {path.name}",
             "flowchart LR",
             "  INTERNET([INTERNET])",
             ""]

    for nid, label in nodes:
        lines.append(f'  {nid}["{label}"]')
    lines.append('')

    # Internet-facing: http/https and smtp/submission
    for srv_name, srv in servers.items():
        for r in (srv.get('rules') or []):
            if r.get('from') and '0.0.0.0/0' in [str(x) for x in r.get('from')]:
                port = str(r.get('port', '')).replace('->', 'to')
                if '80' in port or '443' in port:
                    lines.append(f'  INTERNET -->|{port} http/https| {node_id(srv_name)}')
                if any(p in port for p in ['25', '465', '587']):
                    lines.append(f'  INTERNET -->|{port} smtp / submission| {node_id(srv_name)}')

    # Bastion SSH to all
    bastion_ip = None
    for n, info in servers.items():
        if 'bastion' in (info.get('roles') or []):
            bastion_ip = info.get('ip')
            bastion_node = node_id(n)
            break
    if bastion_ip:
        for n in servers.keys():
            lines.append(f'  {bastion_node} -->|22 SSH| {node_id(n)}')

    # Monitor scrapes (node_exporter)
    monitor_node = None
    monitor_ip = None
    for n, info in servers.items():
        if 'monitor' in (info.get('roles') or []):
            monitor_node = node_id(n)
            monitor_ip = info.get('ip')
            break
    if monitor_node:
        for srv_name, srv in servers.items():
            for r in (srv.get('rules') or []):
                if r.get('port') in (9100, '9100') or 'node_exporter' in str(r.get('name', '')).lower():
                    lines.append(f'  {monitor_node} -->|9100 node_exporter| {node_id(srv_name)}')

    # Webfront -> main by common ports/names
    webfront_node = None
    for n, info in servers.items():
        if 'webfront' in (info.get('roles') or []):
            webfront_node = node_id(n)
            break
    # find main node
    main_node = None
    for n, info in servers.items():
        if 'api_server' in (info.get('roles') or []) or 'main' == n:
            main_node = node_id(n)
            break
    if webfront_node and main_node:
        lines.append(f'  {webfront_node} -->|8000 API| {main_node}')
        lines.append(f'  {webfront_node} -->|8005 messagerie| {main_node}')
        lines.append(f'  {webfront_node} -->|8009 ox_appsuite| {main_node}')

    # DB flows: main/backup -> mysql nodes (detect port 3306)
    for srv_name, srv in servers.items():
        for r in (srv.get('rules') or []):
            port = str(r.get('port', ''))
            if '3306' in port:
                for s in (r.get('from') or []):
                    s_str = str(s)
                    if s_str == '0.0.0.0/0':
                        src_node = 'INTERNET'
                    else:
                        src_node = ip_to_node.get(s_str, node_id(s_str))
                    lines.append(f'  {src_node} -->|3306| {node_id(srv_name)}')

    # IMAP fronts -> stores (ports 143/993/25025)
    for srv_name, srv in servers.items():
        for r in (srv.get('rules') or []):
            port = str(r.get('port', ''))
            if any(p in port for p in ['143', '993', '25025']):
                for s in (r.get('from') or []):
                    s_str = str(s)
                    src_node = ip_to_node.get(s_str, node_id(s_str))
                    lines.append(f'  {src_node} -->|{port} IMAP/LMTP| {node_id(srv_name)}')

    # Backup -> stores rsync (873) and solr edges (8983)
    for srv_name, srv in servers.items():
        for r in (srv.get('rules') or []):
            port = str(r.get('port', ''))
            if '873' in port:
                for s in (r.get('from') or []):
                    s_str = str(s)
                    src_node = ip_to_node.get(s_str, node_id(s_str))
                    lines.append(f'  {src_node} -->|873 rsync| {node_id(srv_name)}')
            if '8983' in port:
                for s in (r.get('from') or []):
                    s_str = str(s)
                    src_node = ip_to_node.get(s_str, node_id(s_str))
                    lines.append(f'  {src_node} -->|8983 solr| {node_id(srv_name)}')

    # SMTP -> filters -> MX chain (detect 10024/10025)
    for srv_name, srv in servers.items():
        for r in (srv.get('rules') or []):
            port = str(r.get('port', ''))
            if any(p in port for p in ['10024', '10025', '10404']):
                for s in (r.get('from') or []):
                    s_str = str(s)
                    src_node = ip_to_node.get(s_str, node_id(s_str))
                    lines.append(f'  {src_node} -->|{port}| {node_id(srv_name)}')

    lines.append('')
    lines.append("  classDef nodeStyle fill:#f9f,stroke:#333,stroke-width:1px;")
    all_nodes = ','.join([n for n, _ in nodes])
    lines.append(f'  class {all_nodes} nodeStyle;')

    (path / 'architecture_diagram.mmd').write_text('\n'.join(lines))


def main():
    inp = Path(sys.argv[1]) if len(sys.argv) > 1 else Path('..') / 'generated' / 'firewall_flattened.yaml'
    outdir = Path('.').resolve()
    raw = inp.read_text()
    raw = raw.replace(': *null', ': []')
    data = yaml.safe_load(raw)
    if data is None:
        data = {}
    servers = data.get('servers', {})

    # copy canonical YAML into outdir
    (outdir / 'firewall_flattened.yaml').write_text(yaml.safe_dump(data, sort_keys=False))

    nodes, ip_to_node = build_nodes(servers)
    write_expanded(outdir, servers, nodes, ip_to_node)
    write_primary(outdir, servers, nodes, ip_to_node)

    print('wrote:', outdir / 'firewall_flattened.yaml', outdir / 'architecture_diagram.mmd', outdir / 'architecture_diagram_expanded.mmd')


if __name__ == '__main__':
    main()
