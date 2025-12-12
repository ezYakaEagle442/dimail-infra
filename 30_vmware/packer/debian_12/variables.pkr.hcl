# Shared variables for both local build and vSphere upload

# Build output
variable "output_directory" {
  type    = string
  default = "output-debian-12"
}

variable "template_name" {
  type    = string
  default = "debian-12-template"
}

variable "vmdk_file" {
  type    = string
  default = "debian-12-template.vmdk"
}

# VM Hardware
variable "vm_cpus" {
  type    = number
  default = 2
  description = "Number of CPU cores"
}

variable "vm_memory" {
  type    = number
  default = 2048
  description = "Memory in MB"
}

variable "ssh_timeout" {
  type    = string
  default = "20m"
  description = "SSH timeout - increase if installation is slow"
}

variable "boot_wait" {
  type    = string
  default = "10s"
  description = "Time to wait after VM starts before boot"
}

variable "disk_size" {
  type    = number
  default = 20480
  description = "Disk size in MB (20GB)"
}

variable "cpu_cores" {
  type    = number
  default = 2
  description = "Number of CPU cores"
}

variable "memory_mb" {
  type    = number
  default = 2048
  description = "Memory in MB (2GB minimum for Debian 12)"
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
  description = "ESXi host (not used for local QEMU build)"
  default     = ""
}

variable "iso_url" {
  type    = string
  default = "https://cdimage.debian.org/cdimage/archive/12.12.0/amd64/iso-cd/debian-12.12.0-amd64-netinst.iso"
  description = "Debian 12 ISO URL"
}

variable "iso_checksum" {
  type    = string
  default = "none"
  description = "Debian 12 ISO checksum validation (set to 'none' to skip)"
}

variable "accelerator" {
  type    = string
  default = "tcg"
  description = "QEMU accelerator: tcg, kvm, hvf"
}

variable "qemu_binary" {
  type    = string
  default = "qemu-system-x86_64"
  description = "QEMU binary path"
}

variable "headless" {
  type    = bool
  default = true
  description = "Run in headless mode (no GUI)"
}

variable "display" {
  type    = string
  default = "none"
  description = "Display type: none, cocoa (macOS), gtk, sdl"
}

variable "cpu_type" {
  type    = string
  default = "max"
  description = "CPU type: max, host, or specific model"
}
