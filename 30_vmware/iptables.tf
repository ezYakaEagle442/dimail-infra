locals {
  ip_by_server = { for name, s in var.servers : name => local.vm_network[name].dmz_ip_v4 }

  iptables_all_roles = distinct(flatten([for s in var.servers : s.roles]))

  iptables_role_to_ips = {
    for role in local.iptables_all_roles : role => [
      for name, s in var.servers : local.vm_network[name].dmz_ip_v4
      if contains(s.roles, role)
    ]
  }

  # Collect rules applicable to each server: global + role-mandatory
  iptables_server_rules = {
    for name, s in var.servers : name => concat(
      local.rules_for_all,
      flatten([ for r in s.roles : lookup(local.mandatory_rules_for_role, r, []) ])
    )
  }

  # Resolve 'from' field (role:..., server:..., or cidr) into concrete cidr lists
  iptables_server_rules_resolved = {
    for name, rules in local.iptables_server_rules : name => [
      for r in rules : merge(r, {
        from_cidrs = startswith(tostring(r.from), "role:") ? (
          lookup(local.iptables_role_to_ips, split(":", tostring(r.from))[1], [])
        ) : startswith(tostring(r.from), "server:") ? (
          [ lookup(local.ip_by_server, split(":", tostring(r.from))[1], "") ]
        ) : [ tostring(r.from) ]
      })
    ]
  }

  # Group servers by network (fallback to "default" when missing)
  networks = distinct([ for name in keys(var.servers) : lookup(local.vm_network[name], "network", "default") ])

  servers_by_network = {
    for net in local.networks : net => [
      for name in keys(var.servers) : name
      if lookup(local.vm_network[name], "network", "default") == net
    ]
  }
}

resource "local_file" "iptables_per_server" {
  for_each = var.servers

  filename = "${path.module}/generated-iptables/${each.key}.rules.v4"
  content  = templatefile("${path.module}/templates/iptables.rules.tmpl", {
    hostname = each.value.hostname
    ip       = local.vm_network[each.key].dmz_ip_v4
    rules    = local.iptables_server_rules_resolved[each.key]
  })
}

output "generated_iptables_files" {
  value = { for k, f in local_file.iptables_per_server : k => f.filename }
}

# They can be later used by ansible, example:
#- name: Load iptables rules for host
#  set_fact:
#    iptables_rules: "{{ lookup('file', 'generated-iptables/' + inventory_hostname + '.rules.json') | from_json }}"
# or directly via: terraform output -json generated_iptables_json_files
resource "local_file" "iptables_per_server_json" {
  for_each = var.servers

  filename = "${path.module}/generated-iptables/${each.key}.rules.json"
  content  = jsonencode({
    hostname = each.value.hostname
    ip       = local.vm_network[each.key].dmz_ip_v4
    rules    = local.iptables_server_rules_resolved[each.key]
  })
}

output "generated_iptables_json_files" {
  value = { for k, f in local_file.iptables_per_server_json : k => f.filename }
}

# Combined files per network (flattened rules for all servers in the network)
resource "local_file" "iptables_per_network" {
  for_each = { for net, names in local.servers_by_network : net => names if length(names) > 0 }

  filename = "${path.module}/generated-iptables/${each.key}.rules.v4"
  content  = join("\n\n", [
    for name in each.value : templatefile("${path.module}/templates/iptables.rules.tmpl", {
      hostname = var.servers[name].hostname
      ip       = local.vm_network[name].dmz_ip_v4
      rules    = local.iptables_server_rules_resolved[name]
    })
  ])
}

resource "local_file" "iptables_per_network_json" {
  for_each = { for net, names in local.servers_by_network : net => names if length(names) > 0 }

  filename = "${path.module}/generated-iptables/${each.key}.rules.json"
  content  = jsonencode({
    network = each.key
    servers = [ for name in each.value : {
      hostname = var.servers[name].hostname
      ip       = local.vm_network[name].dmz_ip_v4
      rules    = local.iptables_server_rules_resolved[name]
    } ]
  })
}

output "generated_iptables_network_files" {
  value = { for k, f in local_file.iptables_per_network : k => f.filename }
}

output "generated_iptables_network_json_files" {
  value = { for k, f in local_file.iptables_per_network_json : k => f.filename }
}
