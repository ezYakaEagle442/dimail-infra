locals {
  list_ssh_keys_names = fileset("${var.config_path}/assets/ssh_keys/", "*")
  list_ssh_keys       = [
    for item in local.list_ssh_keys_names :
      trim(file("${var.config_path}/assets/ssh_keys/${item}"), " \n")
  ]
  ssh_authorized_keys = zipmap(
    local.list_ssh_keys_names,
    local.list_ssh_keys,
  )
}

