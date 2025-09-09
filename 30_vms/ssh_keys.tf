locals {
  ovh_ssh_keys = merge(flatten([
    for region_name, region in var.regions: {
      for key_name, public_key in local.ssh_authorized_keys :
        "${key_name}-${region}" => {
          region     = region
          name       = key_name
          public_key = public_key
        }
    }
  ])...)
}

resource "openstack_compute_keypair_v2" "authorized_key" {
  for_each = local.ovh_ssh_keys

  name       = each.value.name
  region     = each.value.region
  public_key = each.value.public_key
}
