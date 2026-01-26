variable "datacenter" { type = string }
variable "datastore" { type = string }
variable "folder" { type = string }
variable "cluster" { type = string }
variable "resource_pool" { type = string }
variable "esxi_host" { type = string }

variable "template_name" { type = string }

#variable "env" { type = string }
#variable "host_domain" { type = string }

variable "os_type" { type = string }

variable "dns_provider" {
	description = "DNS provider name to sync zones to (eg. \"gandi\"). Null or empty means no external DNS sync."
	type        = string
	#default     = null
	default     = "gandi"
}

variable "gandi_api_key" {
	description = "API key for Gandi LiveDNS (used when dns_provider == \"gandi\")"
	type        = string
	default     = ""
	sensitive   = true
}

variable "gandi_base_url" {
	description = "Base URL for Gandi API"
	type        = string
	default     = "https://api.gandi.net/v5"
}

variable "gandi_personal_access_token" {
	description = "Personal Access Token for Gandi provider (preferred). If empty, `gandi_api_key` will be used for backward compatibility."
	type        = string
	default     = ""
	sensitive   = true
}

#
#variable "networks" {
#  description = "Map of network names to vSphere network objects"
#  type = map(object({
#    name     = string
#    ip_range = string
#  }))
#}
#
#variable "ssh_public_keys" {
#  description = "Map of SSH public keys"
#  type        = map(string)
#}
#
#variable "vms" {
#  description = "Map of VM definitions"
#  type = map(object({
#    hostname       = string
#    size           = string
#    disk_size      = number
#    network        = string
#    private_ip_num = number
#    roles          = list(string)
#    region         = string
#  }))
#}
#
#variable "admin_user" {
#  description = "Username for the main admin user"
#  type        = string
#}
#variable "admin_pass" {
#  description = "Password for the main admin user"
#  type        = string
#}
#variable "ansible_pass" {
#  description = "Password for the ansible user"
#  type        = string
#}
