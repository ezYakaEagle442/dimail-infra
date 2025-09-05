# Variables from common/variables.tf:
# - servers
# - networks
# - volumes
# - network_range
# - kube_apps
# - extra_rules_for_role
# - foreign_spf_ips

variable "env" {
  type = string
}

variable "env_type" {
  type = string
}

variable "global_tags" {
  type = map(string)
}
variable "image_ids" {
  description = "Nom de l'omi utilisée pour les VM"
  type        = map(string)
  default = {
    "bookworm" = "je dirais qu'il vaut mieux une erreur qu'une VM qu'on avait pas prévue"
  }
}
variable "root_region" {
  type = string
}

### variable "extra_rules_for_role" {
###   type = map(list(object({
###     proto = string
###     from  = string
###     port  = string
###     name  = string
###   })))
###   default = {}
### }

### variable "foreign_spf_ips" {
###   type    = list(string)
###   default = []
### }

variable "host_domain" {
  type = string
}

variable "tech_domain" {
  type = string
}

variable "ttl" {
  type    = string
  default = "600"
}

variable "k8s_fqdn" {
  type    = string
  default = ""
}

variable "config_path" {
  description = "Secrets/config repository base path"
  type        = string
}

variable "inbound_peerings" {
  description = "external outscale networks that connects to you"
  type = map(object({
    net_peering_id = string
    cidr           = string
  }))
  default = {}
}
### 
### variable "kube_apps" {
###   description = "liste des applications déployées dans des clusters Kube"
###   type = map(object({
###     services     = list(string)
###     targets      = list(string)
###     app          = string
###     kube         = string
###     source_cidrs = optional(list(string), [])
###   }))
###   default = {}
### }
### 
### 
