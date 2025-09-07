### variable "global_tags" {
###   type = map(string)
### }
### variable "image_ids" {
###   description = "Nom de l'omi utilisée pour les VM"
###   type        = map(string)
###   default = {
###     "bookworm" = "je dirais qu'il vaut mieux une erreur qu'une VM qu'on avait pas prévue"
###   }
### }

# Defining who we are

variable "env" {
  type = object({
    name = string
    type = string
    hosting = string 
  })
  validation {
    condition = contains(["dev", "prod"], var.env.type) && contains(["libvirt", "ovh", "outscale"], var.env.hosting)
    error_message = "Invalid environment name / type / hosting (check var.env)"
  }
}

variable "config_path" {
  description = "Secrets/config repository base path"
  type        = string
}

variable "regions" {
  type = map(string)
}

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

# About networking stuff

variable "network_range" {
  description = "CIDR range in which... something ?"
  type = string
}

variable "networks" {
  type = map(object({
    ip_range  = string
    region    = string
    is_public = bool
  }))
  default = {}
}

variable "extra_rules_for_role" {
  description = "Map listing rules to be added for specific groups, to those already listed in common/rules"
  type = map(list(object({
    proto = string
    from  = string
    port  = string
    name  = string
  })))
  default = {}
}

variable "foreign_spf_ips" {
  type    = list(string)
  default = []
}

variable "global_private_networks" {
  description = "List of private networks to create"
  type = map(object({
    vrack_vlan_id = number
    regions       = list(string)
    cidr          = string
    new_bits      = number
    dns_servers   = set(string)
  }))
  default = {}
}

# About servers

variable "servers" {
  type = map(object({
    hostname        = optional(string)
    region          = optional(string)
    image           = string
    network         = string
    private_ip_num  = optional(number)
    reverse         = optional(string)
    roles           = list(string)
    size            = string
    sql_server_id   = optional(string)
    backup_mail_src = optional(list(string))
    backup_sql_src  = optional(list(string))
    api_sql         = optional(string)
    imap_sql        = optional(string)
    smtp_sql        = optional(string)
    ox_sql          = optional(string)
    ox_name         = optional(string)
    ox_store        = optional(string)
    ox_params       = optional(list(string))
    control_plane   = optional(string)
    kubes           = optional(list(string))
    kube_flavor     = optional(string)
    local_volumes = list(object({
      device_name = string,
      size        = number,
      type        = string
    }))
    volumes = list(object({
      name   = string # C'est le nom dans la variable 'volumes'
      device = optional(string)
      mount  = string
#      size   = number
#      type   = string # n'est pas utilisé dans outscale
    }))
  }))
}

# About volumes

variable "volumes" {
  type = map(object({
    region = string
    size   = number
    type   = string
  }))
}

### variable "k8s_fqdn" {
###   type    = string
###   default = ""
### }
### 
### variable "inbound_peerings" {
###   description = "external outscale networks that connects to you"
###   type = map(object({
###     net_peering_id = string
###     cidr           = string
###   }))
###   default = {}
### }

# About kubism

variable "kube_apps" {
  description = "liste des applications déployées dans des clusters Kube"
  type = map(object({
    services     = list(string)
    targets      = list(string)
    app          = string
    kube         = string
    source_cidrs = optional(list(string), [])
  }))
  default = {}
}


