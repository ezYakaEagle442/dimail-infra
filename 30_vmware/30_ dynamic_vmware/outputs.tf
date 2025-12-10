output "vm_names" {
  value = [for k, vm in vsphere_virtual_machine.vm : vm.name]
}

output "vm_ips" {
  value = { for k, vm in vsphere_virtual_machine.vm : k => vm.default_ip_address }
}