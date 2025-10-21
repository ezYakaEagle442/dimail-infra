locals {
  ovh_secgroups = merge([ for region_name, region in var.regions:
    { for sgname, sgrules in local.sgrules_for_sgname:
      "${sgname}-${region}" => {
        rules = sgrules
        region = region
        sgname = sgname
      }
    }
  ]...)
}

output "ovh_secgroups" {
  value = local.ovh_secgroups
}

resource "openstack_networking_secgroup_v2" "secgroup" {
  for_each    = local.ovh_secgroups
  name        = each.key #"${each.value.name}-${each.value.region}"
  region      = each.value.region
  description = "Security Group ${each.value.sgname} in ${each.value.region}"
}

resource "openstack_networking_secgroup_rule_v2" "secgroup_rule" {
  for_each = merge(flatten([
    for sgnameR, sginfo in local.ovh_secgroups: [
      for idx, rule in sginfo.rules: {
        for idx2, cidr in rule.ip_ranges :
          "${sgnameR}:${rule.name}:${idx}.${idx2}" => {
            cidr     = cidr
            proto    = rule.proto
            port_min = rule.port_min
            port_max = rule.port_max
            region   = sginfo.region
            sgname   = sginfo.sgname
            sgnameR  = sgnameR
          }
        }
      ]
  ])...)
  direction         = "ingress"
  ethertype         = "IPv4"
  region            = each.value.region
  protocol          = each.value.proto
  port_range_min    = each.value.proto == "icmp" ? null : each.value.port_min
  port_range_max    = each.value.proto == "icmp" ? null : each.value.port_max
  remote_ip_prefix  = each.value.cidr
  security_group_id = openstack_networking_secgroup_v2.secgroup[each.value.sgnameR].id
}
