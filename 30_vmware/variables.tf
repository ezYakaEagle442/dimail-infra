// vSphere-specific variables. Common variables (env, host_domain, networks,
// servers, volumes, kube_apps, postfix_global_out_spf, etc.) are declared in
// ../common/variables.tf and reach this module via the common_*.tf symlinks.

variable "datacenter" { type = string }
variable "datastore" { type = string }
variable "folder" { type = string }
variable "cluster" { type = string }
variable "resource_pool" { type = string }
variable "esxi_host" { type = string }

variable "template_name" { type = string }

variable "os_type" {
  type        = string
  description = "Guest OS family of the cloned template. One of: debian, ubuntu."
  validation {
    condition     = contains(["debian", "ubuntu"], var.os_type)
    error_message = "os_type must be \"debian\" or \"ubuntu\"."
  }
}

variable "dmz_dns_servers" {
  description = "Comma-separated DNS resolvers configured on the DMZ interface."
  type        = string
  default     = "138.195.194.23,138.195.194.24"
}

variable "dns_provider" {
  description = "DNS provider name to sync zones to (e.g. \"gandi\"). Empty means no external DNS sync."
  type        = string
  default     = "gandi"
}

variable "gandi_api_key" {
  description = "Legacy API key for Gandi LiveDNS (used when gandi_personal_access_token is empty)."
  type        = string
  default     = ""
  sensitive   = true
}

variable "gandi_personal_access_token" {
  description = "Personal Access Token for Gandi provider (preferred). If empty, gandi_api_key is used."
  type        = string
  default     = ""
  sensitive   = true
}

variable "keep_hosts_together" {
  description = "If true, create a DRS affinity rule that keeps all VMs together on the same host."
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

variable "external_bastion_ip" {
  description = "Optional external bastion IP. Currently consumed only by tfvars wiring; reserved for templates."
  type        = string
  default     = ""
}

variable "dmarc_record_mail" {
  description = "Email address to receive DMARC reports. Empty = no DMARC record."
  type        = string
  default     = ""
}

variable "dmarc_record_policy" {
  description = "DMARC policy (none, quarantine, reject). Empty = no DMARC record."
  type        = string
  default     = ""
}
