variable "vsphere_server" { type = string }
variable "vsphere_user" { type = string }
variable "vsphere_password" { type = string }
variable "datacenter" { type = string }
variable "datastore" { type = string }
variable "folder" { type = string }
variable "cluster" { type = string }
variable "resource_pool" { type = string }
variable "esxi_host" { type = string }
variable "template_name" { type = string }
variable "env" { type = string }
variable "host_domain" { type = string }
variable "os_type" { type = string }

variable "networks" {
  description = "Map of network names to vSphere network objects"
  type = map(object({
    name     = string
    ip_range = string
  }))
}

variable "ssh_public_keys" {
  description = "Map of SSH public keys"
  type        = map(string)
}

variable "vms" {
  description = "Map of VM definitions"
  type = map(object({
    hostname       = string
    size           = string
    disk_size      = number
    network        = string
    private_ip_num = number
    roles          = list(string)
    region         = string
  }))
}

variable "admin_user" {
  description = "Username for the main admin user"
  type        = string
}
variable "admin_pass" {
  description = "Password for the main admin user"
  type        = string
}
variable "ansible_pass" {
  description = "Password for the ansible user"
  type        = string
}