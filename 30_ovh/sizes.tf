
locals {
  vm_flavors = merge([
    for server_name, server in local.servers:
      { "${server.size}-${server.region}" = {
          name = can(local.vm_sizes[server.size]) ? local.vm_sizes[server.size] : server.size
          region = server.region
        }
      }
  ]...)
}

output "sizes" {
  value = local.vm_sizes
}

# Fetch all known sizes in all usefull regions
data "openstack_compute_flavor_v2" "size" {
  for_each = local.vm_flavors
  region = each.value.region
  name   = each.value.name
}
