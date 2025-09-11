locals {
  internal_region_split = regex("^(?<root>.*)-[0-9]$", var.regions["main"])
  root_region = local.internal_region_split.root
}

resource "scaleway_vpc" "dimail" {
  name = "The dimail VPC"
  enable_routing = true
  region = local.root_region
  project_id = var.project_id
}
