resource "openstack_compute_secgroup_v2" "secgroup" {
  for_each = { for t in setproduct(keys(local.sgrules_for_sgname), local.regions) :
    join("-", [t[0], t[1]]) => {
      name   = t[0],
      rules  = local.sgrules_for_sgname[t[0]],
      region = t[1]
    }# if length(local.sgrules_for_sgname[t[0]]) != 0 # comment if you need to remove a secgroup, in order to allow secgroup reference removal from dependencies before destroy.
  }

  region      = each.value.region
  name        = each.key #"${each.value.name}-${each.value.region}"
  description = "Security Group ${each.value.name} in ${each.value.region}"

  dynamic "rule" {
    for_each = merge([
      for rule in each.value.rules: {
        for cidr in rule.ip_ranges:
          "${rule.proto}:${rule.port}:${cidr}" => {
            from_port = tonumber(rule.port != "-1" && strcontains(rule.port, "-") ? split("-", rule.port)[0] : rule.port)
            to_port   = tonumber(rule.port != "-1" && strcontains(rule.port, "-") ? split("-", rule.port)[1] : rule.port)
            proto     = rule.proto
            cidr      = cidr
          }
      }
    ]...)
    content {
      from_port   = rule.value.from_port
      to_port     = rule.value.to_port
      ip_protocol = rule.value.proto
      cidr        = rule.value.cidr
      self        = null
    }
  }
}

resource "openstack_compute_secgroup_v2" "vm_secgroup" {
  # create secgroups in each region for each secgroup type
  for_each = { for t in setproduct(keys(local.vm_secgroup_rules), local.regions) :
    join("-", [t[0], t[1]]) => {
      name   = t[0],
      rules  = local.vm_secgroup_rules[t[0]],
      region = t[1]
    } if length(local.vm_secgroup_rules[t[0]]) != 0 # comment if you need to remove a secgroup, in order to allow secgroup reference removal from dependencies before destroy.
  }

  region      = each.value.region
  name        = "${each.value.name}-${var.env_name}"
  description = "Security Group ${each.value.name} for VMs"

  dynamic "rule" {
    for_each = each.value.rules
    content {
      from_port   = rule.value.port != -1 && strcontains(rule.value.port, "-") ? split("-", rule.value.port)[0] : rule.value.port
      to_port     = rule.value.port != -1 && strcontains(rule.value.port, "-") ? split("-", rule.value.port)[1] : rule.value.port
      ip_protocol = rule.value.ip_protocol
      cidr        = try(rule.value.cidr, null)
      self        = try(rule.value.self, null)
    }
  }
}

## openstack_compute_secgroup_v2 is deprecated
# so we need to use openstack_networking_secgroup_v2
# work in progress to convert the code to use the new resource :

# resource "openstack_networking_secgroup_v2" "vm_secgroup" {
#   for_each = { for t in setproduct(keys(local.vm_secgroup_rules), local.regions) :
#     join("-", [t[0], t[1]]) => {
#       name   = t[0],
#       rules  = local.vm_secgroup_rules[t[0]],
#       region = t[1]
#     }
#   }

#   region      = each.value.region
#   name        = "${each.value.name}-${var.env_name}"
#   description = "Security Group ${each.value.name} for VMs"
#   delete_default_rules = true
# }

# resource "openstack_networking_secgroup_rule_v2" "vm_secgroup_rules" {
#   for_each = { for t in setproduct(keys(local.vm_secgroup_rules), local.regions) :
#     join("-", [t[0], t[1]]) => {
#       name   = t[0],
#       rules  = local.vm_secgroup_rules[t[0]],
#       region = t[1]
#     }
#   }

#   region = each.value.region
#   for rule in each.value.rules {
#     type        = "ingress"
#     direction   = "ingress"
#     ethertype   = "IPv4"
#     security_group_id = openstack_networking_secgroup_v2.vm_secgroup[each.key].id
#     protocol    = rule.ip_protocol
#     port_range_min = rule.port
#     port_range_max = rule.port
#     remote_ip_prefix = rule.cidr
#   }
# }
