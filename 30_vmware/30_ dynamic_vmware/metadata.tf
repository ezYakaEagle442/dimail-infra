locals {
  metadata = {
    for name, vm in var.vms :
    name => jsonencode({
      hostname = vm.hostname
      roles    = vm.roles
      env      = var.env
    })
  }
}