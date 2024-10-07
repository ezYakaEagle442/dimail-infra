locals {
  regions = {
    main   = "${var.root_region}a"
    backup = "${var.root_region}b"
  }

  vm_type = {
    small  = "tinav6.c1r1p3"
    medium = "tinav6.c2r4p3"
    large  = "tinav6.c4r16p3"
    xlarge = "tinav6.c8r64p3"
  }

  list_ssh_keys_names = fileset("${var.config_path}/assets/ssh_keys/", "*")
  list_ssh_keys       = [for item in local.list_ssh_keys_names : file("${var.config_path}/assets/ssh_keys/${item}")]
  ssh_authorized_keys = zipmap(
    local.list_ssh_keys_names,
    local.list_ssh_keys,
  )
}
