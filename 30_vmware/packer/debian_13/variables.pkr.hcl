# Shared variables for both local build and vSphere upload

# Build output
variable "output_directory" {
  type    = string
  default = "output-debian-13"
}

variable "template_name" {
  type    = string
  default = "debian-13-template"
}

variable "vmdk_file" {
  type    = string
  default = "debian-13-template.vmdk"
}

# VM Hardware
variable "vm_cpus" {
  type        = number
  description = "Number of CPU cores"
}

variable "vm_memory" {
  type        = number
  description = "Memory in MB"
}

variable "disk_size" {
  type        = number
  description = "Disk size in MB"
}

# ISO Configuration
variable "iso_url" {
  type        = string
  description = "Debian 13 Testing ISO URL"
}

variable "iso_checksum" {
  type        = string
  description = "ISO checksum"
}

# QEMU Configuration
variable "accelerator" {
  type        = string
  description = "QEMU accelerator (hvf for Mac, kvm for Linux)"
}

variable "qemu_binary" {
  type        = string
  description = "QEMU binary path"
}

variable "headless" {
  type        = bool
  description = "Run in headless mode"
}

variable "display" {
  type        = string
  description = "Display type (none, cocoa, vnc)"
}

variable "boot_wait" {
  type        = string
  description = "Time to wait before boot command"
}

variable "ssh_timeout" {
  type        = string
  description = "SSH timeout"
}

variable "cpu_type" {
  type        = string
  description = "CPU type for QEMU"
}

# vSphere Connection
variable "vsphere_server" {
  type        = string
  description = "vSphere server FQDN"
}

variable "vsphere_user" {
  type        = string
  description = "vSphere username"
}

variable "vsphere_password" {
  type        = string
  sensitive   = true
  description = "vSphere password"
}

# vSphere Resources
variable "datacenter" {
  type        = string
  description = "vSphere datacenter name"
}

variable "datastore" {
  type        = string
  description = "vSphere datastore name"
}

variable "cluster" {
  type        = string
  description = "vSphere cluster name"
}

variable "resource_pool" {
  type        = string
  description = "vSphere resource pool name"
}

variable "network" {
  type        = string
  description = "vSphere network name"
}

variable "folder" {
  type        = string
  default     = "Templates"
  description = "vSphere folder for template"
}

variable "esxi_host" {
  type        = string
  default     = ""
  description = "ESXi host (not used for local QEMU build)"
}