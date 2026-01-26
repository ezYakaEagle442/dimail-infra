variable "vsphere_server" {
  description = "vSphere server"
  type        = string
}

variable "vsphere_user" {
  description = "vSphere username"
  type        = string
}

variable "vsphere_password" {
  description = "vSphere password"
  type        = string
  sensitive   = true
}

variable "datacenter" {
  description = "vSphere data center"
  type        = string
}

variable "cluster" {
  description = "vSphere cluster"
  type        = string
}

variable "resource_pool" {
  description = "vSphere resource pool"
  type        = string
}

variable "datastore" {
  description = "vSphere datastore"
  type        = string
}

variable "folder" {
  description = "vSphere folder"
  type        = string
}

variable "network_name" {
  description = "vSphere network name"
  type        = string
}

variable "ubuntu_name" {
  description = "Ubuntu name (ie: image_path)"
  type        = string
}

variable "disk_size" {
  description = "Main disk size"
  type        = number
}

variable "num_cpus" {
  description = "Number of CPUs"
  type        = number
}

variable "memory" {
  description = "RAM size in megabytes"
  type        = number
}

variable "vms" {
  description = "List of VMs to deploy"
  type = map
}

variable "esxi_host" {
  description = "ESXi host to pin VMs to"
  type        = string
}

variable "closed_network_name" {
  description = "Name of the closed/private network"
  type        = string
}

variable "os_type" {
  description = "Operating system type (ubuntu or debian)"
  type        = string
  default     = "ubuntu"
}
