output "vm_ips" {
  description = "IP addresses for all VMs"
  value = {
    for vm_key, vm in vsphere_virtual_machine.allvms : vm_key => {
      name                = vm.name
      public_ip           = var.vms[vm_key].ip
      public_gateway      = var.vms[vm_key].gateway
      private_ip_1        = var.vms[vm_key].private_ip_1
      private_gateway_1   = var.vms[vm_key].gateway_private_1
      private_ip_2        = var.vms[vm_key].private_ip_2
      private_gateway_2   = var.vms[vm_key].gateway_private_2
      guest_ip            = length(vm.guest_ip_addresses) > 0 ? vm.guest_ip_addresses[0] : "pending"
    }
  }
}

output "vm_summary" {
  description = "Summary of all VMs"
  value = [
    for vm_key, vm in vsphere_virtual_machine.allvms :
    "${var.vms[vm_key].hostname}: Public=${var.vms[vm_key].ip} (gw=${var.vms[vm_key].gateway}), Frontend=${var.vms[vm_key].private_ip_1} (gw=${var.vms[vm_key].gateway_private_1}), Backend=${var.vms[vm_key].private_ip_2} (gw=${var.vms[vm_key].gateway_private_2})"
  ]
}