// Terraform-side generator for the same Ansible dynamic-inventory artifacts
// produced by 40_ansible/inventory_vmware/__main__.py --write-all.
//
// Useful for: airgapped/offline preview, pre-apply diffs, CI inventory snapshots.
// Both views write to <module>/generated_inventory/{inventory.json,yaml,ini}.
//
// SOURCE OF TRUTH:
//   - TF view: var.servers / var.networks / var.kube_apps (this module).
//             Reflects tfvars BEFORE apply. No vSphere connection needed.
//   - PY view: live vSphere read of dimail_metadata custom attribute.
//             Reflects what's actually deployed.
//
// CONVERGENCE STATUS (post fqdn + hostname alignment):
//   - Groups: ✓ identical set, identical host membership
//   - Host count: ✓ identical
//   - INI sections: ✓ identical
//   - Per-host private_ip / public_ip / ip / env / fqdns: ✓ converge after
//     `terraform apply` (vSphere metadata refresh) + python re-run
//
// REMAINING SEMANTIC DIFFS (won't go away):
//
//   TF-only keys (leak from common/metadata.tf merge):
//     - Is_public, Name, ip, roles                         (all 31 hosts)
//     - ox-8_app, ox-8_kube, ox-8_access, ox-8_services,
//       ox-8_source_cidrs, ox-8_targets, ox-8_params       (webfront role)
//     - sql_server_id                                       (sql_master role)
//     - external_in_mx, external_in_mx_prio                 (api_server role)
//     Reason: inv_hostvars = merge(local.metadata[name], {...}). Strip the
//     merge if you need exact PY parity — but you lose the role-conditional
//     payload TF already has for free.
//
//   PY-only keys (live vSphere read — TF cannot replicate):
//     - vsphere_custom_attributes  (all 31 hosts, including dimail_metadata JSON blob)
//     - kube_apps_meta             (1 host, monitor)
//
//   Value-shape diffs:
//     - kube_apps: TF emits list ['ox-8'] (per common/metadata.tf); PY emits
//       nested dict {'ox-8': {access, app, kube, services, targets, ...}}.
//       2 hosts affected (webfront01/02). Cosmetic — same info, different shape.
//
// ALIGNED FIELDS (after recent edits):
//   - priv_fqdn / tech_fqdn / ansible_ssh_host → use server map key (not hostname).
//   - hostname → server map key. The original `server.hostname` field is no
//     longer exposed in inventory; consult the tfvars or `local.inv_hostname`
//     if you need the human name override.

locals {
  // ---------- per-host vars ----------
  // fqdn uses the SERVER MAP KEY (matches common/metadata.tf + python inventory).
  // The `hostname` field is exposed separately for callers that want it.
  inv_hostname  = { for name, s in var.servers : name => coalesce(try(s.hostname, null), name) }
  inv_priv_fqdn = { for name, s in var.servers : name => "${name}.priv.${var.host_domain}" }
  inv_tech_fqdn = { for name, s in var.servers : name => "${name}.${var.host_domain}" }

  inv_hostvars = {
    for name, server in var.servers : name => merge(
      local.metadata[name],
      {
        hostname         = name
        env              = var.env.name
        public_ip        = local.vm_network[name].dmz_ip_v4
        private_ip       = local.vm_network[name].priv1_ip_v4
        ip               = local.vm_network[name].dmz_ip_v4
        tech_fqdn        = local.inv_tech_fqdn[name]
        priv_fqdn        = local.inv_priv_fqdn[name]
        ansible_ssh_host = local.inv_priv_fqdn[name]
        is_public        = try(var.networks[server.network].is_public, false)
        // Mirror metadata.tf block_dev + derived storage (scsi-0:0:N:0 paths).
        block_dev = [
          for idx, vol in try(server.volumes, []) : {
            name        = vol.name
            vmdk_path   = vsphere_virtual_disk.volumes[vol.name].vmdk_path
            vmdk_id     = vsphere_virtual_disk.volumes[vol.name].id
            datastore   = data.vsphere_datastore.ds.name
            controller  = 0
            unit_number = 1 + length(try(server.local_volumes, [])) + idx
            mount       = try(vol.mount, null)
          }
        ]
        storage = [
          for idx, vol in try(server.volumes, []) : {
            name           = vol.name
            mount          = try(vol.mount, null)
            unit_number    = 1 + length(try(server.local_volumes, [])) + idx
            by_path_suffix = "scsi-0:0:${1 + length(try(server.local_volumes, [])) + idx}:0"
            by_path_glob   = "/dev/disk/by-path/*scsi-0:0:${1 + length(try(server.local_volumes, [])) + idx}:0"
          }
        ]
      }
    )
  }

  // ---------- groups (role → hosts) ----------
  inv_all_roles = distinct(flatten([for n, s in var.servers : s.roles]))

  inv_role_groups = {
    for role in local.inv_all_roles :
    role => {
      hosts = sort([for n, s in var.servers : n if contains(s.roles, role)])
    }
  }

  // ---------- features.yml (group_vars for mecol) — best-effort ----------
  // Loaded only when var.config_path is set and the file exists. Avoids
  // hard-coupling terraform to ansible group_vars layout.
  inv_features_path = try("${var.config_path}/group_vars/mecol/features.yml", "")
  inv_features_yaml = local.inv_features_path != "" && fileexists(local.inv_features_path) ? file(local.inv_features_path) : "{}"
  inv_mecol_vars    = yamldecode(local.inv_features_yaml)

  // ---------- baseline groups ----------
  inv_baseline_groups = {
    mecol = {
      hosts = sort(keys(var.servers))
      vars  = local.inv_mecol_vars
    }
    (var.env.name) = {
      hosts = sort(keys(var.servers))
    }
    (var.env.hosting) = {
      hosts = sort(keys(var.servers))
    }
  }

  // ---------- final inventory dict ----------
  inv_full = merge(
    {
      all   = { hosts = [] }
      _meta = { hostvars = local.inv_hostvars }
    },
    local.inv_role_groups,
    local.inv_baseline_groups,
  )

  // ---------- INI rendering (built in HCL — no external template file) ----------
  inv_group_names = sort([for g, _ in local.inv_full : g if g != "_meta" && g != "all"])

  inv_ini_lines = flatten([
    for g in local.inv_group_names : concat(
      length(try(local.inv_full[g].hosts, [])) > 0 ? concat(
        ["[${g}]"],
        [for h in local.inv_full[g].hosts :
          try(local.inv_hostvars[h].ansible_ssh_host, "") != "" ?
          "${h} ansible_ssh_host=${local.inv_hostvars[h].ansible_ssh_host}" :
          h
        ],
        [""],
      ) : [],
      length(try(local.inv_full[g].vars, {})) > 0 ? concat(
        ["[${g}:vars]"],
        [for k, v in local.inv_full[g].vars :
          "${k}=${
            can(tobool(v)) ? lower(tostring(v)) :
            (can(tolist(v)) || can(tomap(v))) ? jsonencode(v) :
            tostring(v)
          }"
        ],
        [""],
      ) : [],
    )
  ])

  inv_ini_content = join("\n", local.inv_ini_lines)
}

// ---------- file outputs (mirrors iptables.tf / dns.tf pattern) ----------
// Files land in ${path.module}/generated_inventory/. Ansible can consume
// directly with `-i 30_vmware/generated_inventory/inventory.json` or copy/sync
// into 40_ansible/inventory_vmware/generated_inventory/ if you want both
// sources of truth side-by-side.

resource "local_file" "inventory_json" {
  filename        = "${path.module}/generated_inventory/inventory.json"
  content         = jsonencode(local.inv_full)
  file_permission = "0644"
}

resource "local_file" "inventory_yaml" {
  filename        = "${path.module}/generated_inventory/inventory.yaml"
  content         = yamlencode(local.inv_full)
  file_permission = "0644"
}

resource "local_file" "inventory_ini" {
  filename        = "${path.module}/generated_inventory/inventory.ini"
  content         = local.inv_ini_content
  file_permission = "0644"
}

output "generated_inventory_files" {
  value = {
    json = local_file.inventory_json.filename
    yaml = local_file.inventory_yaml.filename
    ini  = local_file.inventory_ini.filename
  }
}
