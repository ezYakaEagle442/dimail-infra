resource "local_file" "ssh_config" {
  for_each = fileset("${var.config_path}/assets/ssh_keys", "*")
  filename = "../outputs/ssh_config_${var.env.name}_${each.value}"
  content  = templatefile("${path.module}/../common/templates/ssh_config.tftpl", {
    host_domain = var.host_domain
    skip_jumphost_for_bastion = length(keys(local.wireguard_servers)) > 0
    bastion_priv_fqdn = local.bastion_priv_fqdns[0]
    jumphost = length(keys(local.wireguard_servers)) > 0 ? local.bastion_priv_fqdns[0] : local.bastion_public_fqdns[0]
    username = each.value
  })
}
