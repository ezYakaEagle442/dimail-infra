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
  description = "The name of the platform, the hosting type (outscale, ovh, libvirt, scaleway) and either if it is dev or prod."
  type = object({
    name = string
    type = string
    hosting = string
  })
  validation {
    condition = contains(["libvirt", "ovh", "outscale", "scaleway", "proxmox", "vmware"], var.env.hosting)
    error_message = "Invalid env hosting (must be one of 'libvirt', 'ovh', 'scaleway' or 'outscale')"
  }
  validation {
    condition = contains(["dev", "prod"], var.env.type)
    error_message = "Invalid env type (must be 'prod' or 'dev')"
  }
}

variable "config_path" {
  description = "Secrets/config repository base path"
  type        = string
}

variable "regions" {
  description = "The regions in which we do have servers, volumes and networks. At least two."
  type = map(string)
}

variable "host_domain" {
  description = "The domain name related to the hosting."
  type = string
}

variable "tech_domain" {
  description = "The technical domain. The one that our clients are going to add in the DNS as CNAMEs, and that will move when a production platform moves around."
  type = string
}

variable "ttl" {
  description = "The TTL for the DNS records that terraform will create for the platform."
  type    = string
  default = "600"
}

# About networking stuff

variable "network_range" {
  description = "CIDR range in which... something ?"
  type = string
  default = ""
}

variable "networks" {
  type = map(object({
    name      = optional(string)
    ip_range  = string
    region    = string
    is_public = optional(bool)
  }))
  default = {}
  validation {
    # All networks must be in declared regions
    condition = alltrue([
      for name, network in var.networks:
        can(var.regions[network.region])
    ])
    error_message = "At least one network (from var.networks) is in a region that is not declared in var.regions"
  }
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
  description = "IP addresses that should be added to our SPF record (we automaticaly include the ones of servers having role smtp)."
  type    = list(string)
  default = []
}

variable "global_private_networks" {
  # Regions may be from var.regions, or raw region names. No consistency check.
  description = "List of private networks to create (cross-region networks, only available on OVH)"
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
  description = "The servers we are going to setup in this platform."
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
    wg_address = optional(string)
  }))
  validation {
    # If a region is on the server, must be declared
    condition = alltrue([ for name, server in var.servers : server.region != null ? can(var.regions[server.region]) : true ])
    error_message = "Region for at least one server is not declared in var.regions"
  }
  validation {
    # If a network is set on the server, must be declared
    condition = alltrue([ for name, server in var.servers : can(server.network) ? can(var.networks[server.network]) : true ])
    error_message = "Network for at least one server is not declared in var.networks"
  }
  validation {
    # Each volume attached to the server is declared in var.volumes
    condition = alltrue(flatten([
      for name, server in var.servers: [
        for vol in server.volumes:
          can(var.volumes[vol.name])
      ]
    ]))
    error_message = "At least one server is attaching a volume which does not exist."
  }
  validation {
    # Each volume attached to the server is in the same region as its network
    condition = alltrue(flatten([
      for name, server in var.servers: [
        for vol in server.volumes:
          var.volumes[vol.name].region == var.networks[server.network].region
      ]
    ]))
    error_message = "At least one server is attaching a volume from a different region."
  }
  validation {
    # If both network and region are declared, they must be consistent
    condition = alltrue([ for name, server in var.servers : can(server.network) && server.region != null ? server.region == var.networks[server.network].region : true ])
    error_message = "Network and region are not consistent for at least one server"
  }
  validation {
    # If region is declared on the server, all the volumes attached to it are in the same region
    condition = alltrue(flatten([ for name, server in var.servers : server.region != null ? [
      for vol in server.volumes :
        var.volumes[vol.name].region == server.region
      ] : [ ] ]))
    error_message = "At least one server is attaching a volume from a different region than its network."
  }
}

# About volumes

variable "volumes" {
  type = map(object({
    region = string
    size   = number
    type   = string
  }))
  validation {
    # All volumes must be in declared regions
    condition = alltrue([
      for name, volume in var.volumes:
        can(var.regions[volume.region])
    ])
    error_message = "At least one volume is in a region that is not declared in var.regions"
  }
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
  validation {
    condition = alltrue([
      for name, app in var.kube_apps:
        strcontains(app.kube, ".") ?
          app.source_cidrs != null && length(app.source_cidrs) > 0 :
          can(var.servers[app.kube]) && contains(var.servers[app.kube].roles, "kube")
    ])
    error_message = "The source_cidr attribute is mandatory for external kube apps. Internal kubes must be in var.servers and have the 'kube' role."
  }
  validation {
    # All services must be <role_name>:...
    condition = alltrue(flatten([
      for name, app in var.kube_apps: [
        for service in app.services:
          length(local.servers_for_role[split(":", service)[0]]) > 0
      ]
    ]))
    error_message = "The services attribute of a kube_app must be '<role_name>:port(s)' where role_name exists for at least one server in var.servers"
  }
  validation {
    # All targets must be <role_name>:...
    condition = alltrue(flatten([
      for name, app in var.kube_apps: [
        for target in app.targets:
          length(local.servers_for_role[split(":", target)[0]]) > 0
      ]
    ]))
    error_message = "The targets attribut of a kube_app must be '<role_name:port(s)' where role_name exists for at least one server in var.servers"
  }
}

variable "dkim_selector" {
  description = "selecteur DKIM utilisé dans la création des domaines testing et system"
  type = string
  default = "ox2024"
}

variable "wireguard" {
  description = "wireguard keys to enable on bastion hosts, leave empty to disable wireguard"
  type = object({
    subnet = optional(string)
    users = optional(map(object({
      allowed_ips = string
      public_key  = string
    })))
  })
  default = {}
}
