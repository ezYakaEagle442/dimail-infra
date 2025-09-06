### variable "env" {
###   type = string
### }
### 
### variable "env_type" {
###   type = string
### }
### 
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

variable "regions" {
  type = map(string)
}

variable "network_range" {
  type = string
}

variable "networks" {
  type = map(object({
    ip_range  = string
    region    = string
    is_public = bool
  }))
}

### variable "root_region" {
###   type = string
### }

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

# maildir"      = { region = "main", mount = "/var/mail", size = 200, type = "high-speed" },
variable "volumes" {
  type = map(object({
    region = string
    size   = number
    type   = string
  }))
}

variable "extra_rules_for_role" {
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

### variable "host_domain" {
###   type = string
### }
### 
### variable "tech_domain" {
###   type = string
### }
### 
### variable "ttl" {
###   type    = string
###   default = "600"
### }
### 
### variable "k8s_fqdn" {
###   type    = string
###   default = ""
### }
### 
### variable "config_path" {
###   description = "Secrets/config repository base path"
###   type        = string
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


