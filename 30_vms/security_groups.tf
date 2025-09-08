### TODO: delete this block when no more platforms need to delete compute_segroups
### terraform provider stupidously deletes secgroups before removing them from networks, making hard to delete rules
###

### resource "openstack_compute_secgroup_v2" "secgroup" {
###   for_each = { for t in setproduct(keys(local.sgrules_for_sgname), local.regions) :
###     join("-", [t[0], t[1]]) => {
###       name   = t[0],
###       rules  = local.sgrules_for_sgname[t[0]],
###       region = t[1]
###     }# if length(local.sgrules_for_sgname[t[0]]) != 0 # comment if you need to remove a secgroup, in order to allow secgroup reference removal from dependencies before destroy.
###   }
### 
###   region      = each.value.region
###   name        = each.key #"${each.value.name}-${each.value.region}"
###   description = "Security Group ${each.value.name} in ${each.value.region}"
### 
###   dynamic "rule" {
###     for_each = merge([
###       for rule in each.value.rules: {
###         for cidr in rule.ip_ranges:
###           "${rule.proto}:${rule.port}:${cidr}" => {
###             from_port = tonumber(rule.port != "-1" && strcontains(rule.port, "-") ? split("-", rule.port)[0] : rule.port)
###             to_port   = tonumber(rule.port != "-1" && strcontains(rule.port, "-") ? split("-", rule.port)[1] : rule.port)
###             proto     = rule.proto
###             cidr      = cidr
###           }
###       }
###     ]...)
###     content {
###       from_port   = rule.value.from_port
###       to_port     = rule.value.to_port
###       ip_protocol = rule.value.proto
###       cidr        = rule.value.cidr
###       self        = null
###     }
###   }
### }
### 

locals {
  secgroups = { for t in setproduct(keys(local.sgrules_for_sgname), local.regions) :
    join("-", [t[0], t[1]]) => {
      name   = t[0],
      rules  = local.sgrules_for_sgname[t[0]],
      region = t[1]
    }# if length(local.sgrules_for_sgname[t[0]]) != 0 # comment if you need to remove a secgroup, in order to allow secgroup reference removal from dependencies before destroy.
  }
  secgroups_rules = merge(flatten([ for sgname, sg in local.secgroups: 
    [ for rule in sg.rules: {
        for cidr in rule.ip_ranges:
          "${sgname}:${rule.proto}:${rule.port}:${cidr}" => {
            from_port = tonumber(rule.port == "-1" ? "1" : ( strcontains(rule.port, "-") ? split("-", rule.port)[0] : rule.port ))
            to_port   = tonumber(rule.port == "-1" ? "65535" : ( strcontains(rule.port, "-") ? split("-", rule.port)[1] : rule.port ))
            proto     = rule.proto
            cidr      = cidr
            sgname    = sgname
          }
        }
     ]
  ])...)
}

resource "openstack_networking_secgroup_v2" "secgroup" {
  for_each = local.secgroups
  name        = each.key #"${each.value.name}-${each.value.region}"
  region      = each.value.region
  description = "Security Group ${each.value.name} in ${each.value.region}"
}

resource "openstack_networking_secgroup_rule_v2" "secgroup_rule" {
  for_each = local.secgroups_rules
  direction         = "ingress"
  ethertype         = "IPv4"
  region            = openstack_networking_secgroup_v2.secgroup[each.value.sgname].region
  protocol          = each.value.proto
  port_range_min    = each.value.proto == "icmp" ? null : each.value.from_port
  port_range_max    = each.value.proto == "icmp" ? null : each.value.to_port
  remote_ip_prefix  = each.value.cidr
  security_group_id = openstack_networking_secgroup_v2.secgroup[each.value.sgname].id
}
