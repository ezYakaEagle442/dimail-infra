locals {
  ssh_authorized_keys = {
    for admin_user in fileset("${var.config_path}/assets/ssh_keys/", "*"):
      "${admin_user}" => split("\n", trim(file("${var.config_path}/assets/ssh_keys/${admin_user}"), " \n"))
  }
}

