locals {
  ssh_bastion = local.bastion_names[0] 
}

resource "local_file" "ssh_config" {
  for_each = local.ssh_authorized_keys
  filename = "../outputs/ssh_config_${var.env.name}_${each.key}"
  content  = templatefile("ssh_config.tftpl", {
    username = each.key
    host_domain = var.host_domain
    ssh_servers = jsonencode(local.server_public_ip)
    ssh_bastion = local.ssh_bastion
  })
}
