# Variables from common/variables.tf:
# - env
# - servers
# - networks
# - volumes
# - network_range
# - kube_apps
# - extra_rules_for_role
# - foreign_spf_ips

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

variable "inbound_peerings" {
  description = "external outscale networks that connects to you"
  type = map(object({
    net_peering_id = string
    cidr           = string
  }))
  default = {}
}

variable "vpn" {
  description = "external outscale vpn"
  type = any
  default = {}
}

