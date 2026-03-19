locals {
  scw_regions = {
    for name, zone in var.regions:
      name => regex("^(?<root>.*)-[0-9]$", zone).root
  }
  scw_regions_set = toset([for name, region in local.scw_regions: region ])
  #internal_region_split = regex("^(?<root>.*)-[0-9]$", var.regions["main"])
  #root_region = local.internal_region_split.root
}

resource "scaleway_vpc" "dimail" {
  for_each = local.scw_regions_set
  name = "The dimail VPC (${each.key})"
  enable_routing = true
  region = each.value
  project_id = var.project_id
}
