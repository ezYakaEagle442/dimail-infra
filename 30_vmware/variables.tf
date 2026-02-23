// Declared here so the root module accepts an optional SPF IP from var-files
variable "postfix_global_out_spf" {
  description = "Optional global SPF IP to append to _spf.tech (e.g. 138.195.193.100)"
  type        = string
  default     = ""
}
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

variable "keep_hosts_together" {
	description = "If true, create a DRS affinity rule that keeps all VMs together on the same host"
	type        = bool
	default     = false
}

variable "external_in_mx" {
	description = "External MX host for inbound mail (FQDN without trailing dot). Empty = none."
	type        = string
	default     = ""
}

variable "external_in_mx_prio" {
	description = "Priority for the external MX record (as a string, e.g. \"5\")."
	type        = string
	default     = "10"
}

variable "dmarc_record_mail" {
	description = "Email address to receive DMARC reports (eg. postmaster@domain). Empty = no DMARC record."
	type        = string
	default     = ""
}

variable "dmarc_record_policy" {
	description = "DMARC policy (eg. none, quarantine, reject). Empty = no DMARC record."
	type        = string
	default     = ""
}
