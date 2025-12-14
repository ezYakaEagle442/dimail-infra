locals {
  vmware_metadata = {for name, server in var.servers :
    name => merge(
      local.metadata[name],
      { 
        "roles": toset(concat(server.roles, [var.env.name, "mecol"])),
        "ip": local.vm_network[name].dmz_ip_v4 
      }
    )
  }
}
