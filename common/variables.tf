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
    hostname              = optional(string)
    region                = optional(string)
    image                 = string
    network               = string
    private_ip_num        = optional(number)
    reverse               = optional(string)
    roles                 = list(string)
    size                  = string
    sql_server_id         = optional(string)
    backup_mail_src       = optional(list(string))
    backup_sql_src        = optional(list(string))
    api_sql               = optional(string)
    idp_flavor            = optional(string)
    imap_sql              = optional(string)
    smtp_sql              = optional(string)
    object_store_flavor   = optional(string)
    ox_sql                = optional(string)
    ox_name               = optional(string)
    ox_store              = optional(string)
    ox_params             = optional(list(string))
    control_plane         = optional(string)
    kubes                 = optional(list(string))
    kube_flavor           = optional(string)
    local_volumes         = list(object({
      device_name    = string,
      size           = number,
      type           = string
    }))
    volumes = list(object({
      name   = string # C'est le nom dans la variable 'volumes'
      device = optional(string)
      mount  = string
    }))
    wg_address = optional(string)
    metadata = optional(map(string))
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
  validation {
    # All the roles of the server must exist
    condition = alltrue(flatten([
      for name, server in var.servers: [
        for role in server.roles: contains(local.all_roles, role)
      ]
    ]))
    error_message = jsonencode(flatten([
      for name, server in var.servers: [
        for role in server.roles: contains(local.all_roles, role) ? [] : [ "The role ${role} for server ${name} does not exist" ]
      ]
    ]))
  }
  validation {
    # Some roles must have a public IP address, check we are consistent
    condition = alltrue(flatten([ 
      for name, server in var.servers: [
        for role in server.roles: contains(local.public_ip_roles, role) ? [ var.networks[server.network].is_public ] : []
      ]
    ]))
    error_message = jsonencode(flatten([
      for name, server in var.servers: [
        for role in server.roles: contains(local.public_ip_roles, role) ?
          [ var.networks[server.network].is_public ? [] : ["Server ${name} must be public for role ${role}."] ] : []
      ]
    ]))
#    error_message = "Some roles require a public address, check your configuration"
  }
  validation {
    # If server has role 'backup_sql' it must have 'backup_sql_src'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "backup_sql") ? [
      server.backup_sql_src != null
    ] : [] ]))
    error_message = "With role 'backup_sql' the 'backup_sql_src' attribute is required."
  }
  validation {
    # If server has role 'backup_sql' each server listed in backup_sql_src must have role 'sql_master'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "backup_sql") ? [
      for src in server.backup_sql_src:
         contains(var.servers[split(":",src)[0]].roles, "sql_master")
    ] : [] ]))
    error_message = "In the 'backup_sql_src' list, each value must be <server>:<sql_id> with <server> having role 'sql_master'."
  }
  validation {
    # If server has role 'backup_mail' it must have 'backup_mail_src'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "backup_mail") ? [
      server.backup_mail_src != null
    ] : [] ]))
    error_message = "With role 'backup_mail' the 'backup_mail_src' attribute is required."
  }
  validation {
    # If server has role 'backup_mail' each server listed in 'backup_mail_src' must have role 'imap_store'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "backup_mail") ? [
      for mail_srv in server.backup_mail_src:
        contains(var.servers[mail_srv].roles, "imap_store")
    ] : [] ]))
    error_message = "In the 'backup_mail_src' list, each value must be a server having role 'imap_store'."
  }
  validation {
    # If server has role 'api_server' it must have 'api_sql'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "api_server") ? [
      server.api_sql != null
    ] : [] ]))
    error_message = "With role 'api' the 'api_sql' attribute is required."
  }
  validation {
    # If server has role 'imap_front' or 'imap_store' the 'imap_sql' attribute is required
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "imap_front") || contains(server.roles, "imap_store") ? [
      server.imap_sql != null
    ] : [] ]))
    error_message = "With role 'imap_front' or 'imap_store' the 'imap_sql' attribute is required."
  }
  validation {
    # If server has role 'smtp' (or 'mx'?) the 'smtp_sql' attribute is required
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "smtp") ? [
      server.smtp_sql != null
    ] : [] ]))
    error_message = "With role 'smtp' the 'smtp_sql' attribute is required."
  }
  validation {
    # If server has role 'ox' the 'ox_sql', 'ox_name', 'ox_store' and 'ox_params' attributes are required
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "ox") ? [
      server.ox_sql != null, server.ox_name != null, server.ox_store != null, server.ox_params != null
    ] : [] ]))
    error_message = "With role 'ox', the 'ox_sql', 'ox_name', 'ox_store' and 'ox_params' attributes are required."
  }
  validation {
    # If server has any '_sql' attribute, it must be an sql server
    condition = alltrue(flatten([for name, server in var.servers : [
      for attr, attr_value in server: endswith(attr, "_sql") && attr_value != null ? [
        strcontains(attr_value, " on ") ? [ 
          contains(var.servers[split(" on ", attr_value)[0]].roles, "sql_master"),
          contains(var.servers[split(" on ", attr_value)[1]].roles, "backup_sql"),
          anytrue([ for src in var.servers[split(" on ", attr_value)[1]].backup_sql_src:
            startswith(src, split(" on ", attr_value)[0])
          ])
        ] : [
          contains(var.servers[attr_value].roles, "sql_master")
        ]
      ] : []
    ]]))
    error_message = "There is (somewhere) an _sql attribute with a value which is not 'server' (which is an sql_master) or 'master on backup' (where master is an sql_master and backup be a backup_sql of that master). Have fun finding the wrong attribute..."
  }
# Redondant avec le contrôle précédent, mais donne un message d'erreur plus clair...
#  validation {
#    # If server has role 'api_server' the 'api_sql' must be an sql server
#    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "api_server") ? [
#      strcontains(server.api_sql, " on ") ? [ 
#        contains(var.servers[split(" on ", server.api_sql)[0]].roles, "sql_master"),
#        contains(var.servers[split(" on ", server.api_sql)[1]].roles, "backup_sql"),
#        anytrue([ for src in var.servers[split(" on ", server.api_sql)[1]].backup_sql_src:
#          startswith(src, split(" on ", server.api_sql)[0])
#        ])
#      ] : [
#        contains(var.servers[server.api_sql].roles, "sql_master")
#      ]
#    ] : [] ]))
#    error_message = "With role 'api_server' the 'api_sql' attribute must be a valid sql server ('master' or 'master on slave')."
#  }
  validation {
    # If server has role 'kubectl' it must have 'kubes' attribute
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "kubectl") ? [
      server.kubes != null
    ] : [] ]))
    error_message = "With role 'kubectl' the attribute 'kubes' is required."
  }
  validation {
    # If server has role 'kubectl' each value in 'kubes' must be a server
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "kubectl") ? [
      for kube_srv in server.kubes: can(var.servers[kube_srv])
    ] : [] ]))
    error_message = jsonencode(flatten([for name, server in var.servers : contains(server.roles, "kubectl") ? [
      for kube_srv in server.kubes: can(var.servers[kube_srv]) ? [] : [
        "Server ${name} lists server ${kube_srv} in its 'kubes' attribute, but ${kube_srv} is not a server."
      ]
    ] : [] ]))
  }
  validation {
    # If server has role 'kubectl' each server listed in 'kubes' must have role 'kube'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "kubectl") ? [
      for kube_srv in server.kubes:
        contains(var.servers[kube_srv].roles, "kube")
    ] : [] ]))
    error_message = jsonencode(flatten([
      for name, server in var.servers : contains(server.roles, "kubectl") ? [
        for kube_srv in server.kubes:
          contains(var.servers[kube_srv].roles, "kube") ? [] : [
            "Server ${name} lists server ${kube_srv} in the kubes attribut, but ${kube_srv} does not have the 'kube' role."
          ]
    ] : [] ]))
  }
  validation {
    # If server has role 'kube_worker' is must have 'control_plane' attribute
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "kube_worker") ? [
      server.control_plane != null
    ] : [] ]))
    error_message = "With role 'kube_worker' the attribute 'control_plane' is required."
  }
  validation {
    # If server has role 'kube_worker' it's control_plane must have role kube
    condition  = alltrue(flatten([for name, server in var.servers : contains(server.roles, "kube_worker") ? [
      contains(var.servers[server.control_plane].roles, "kube")
    ] : [] ]))
    error_message = "With role 'kube_worker' the attribute 'control_plane' must be a server having role 'kube'."
  }
  validation {
    # If server has role 'kube' it must have 'kube_flavor' attribute
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "kube") ? [
      server.kube_flavor != null
    ] : [] ]))
    error_message = "With role 'kube' the attribute 'kube_flavor' is required."
  }
  validation {
    # If server has role 'kube' it must have a 'kube_flavor' that is either 'k3s' or 'rke2'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "kube") ? [
      contains(["k3s", "rke2"], server.kube_flavor)
    ] : [] ]))
    error_message = "The 'kube_flavor' must be either 'k3s' or 'rke2'."
  }
  # TODO: Si un serveur a le role 'kube', il doit y avoir (au moins) un serveur avec le role 'kubectl' qui le référence dans ses 'kubes'
  validation {
    # If server has role 'wireguard' it must have 'wg_address'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "wireguard") ? [
      can(server.wg_address), server.wg_address != null
    ] : [ ] ]))
    error_message = "With role 'wireguard' the 'wg_address' attribute is required."
  }
  validation {
    # If server has role 'wireguard' the 'wg_address' must be an CIDR ip address
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "wireguard") ? [
      can(cidrhost(server.wg_address, 0))
    ] : [ ] ]))
    error_message = "The 'wg_address' must be an IP address in a subnet. (syntax)"
  }
  validation {
    # If server has role 'object_store' it must have 'object_flavor'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "object_store") ? [
      server.object_store_flavor != null
    ] : [] ]))
    error_message = "With role 'object_store' the 'object_store_flavor' attribute is required."
  }
  validation {
    # If 'ox_store' targets a server, server must have 'object_store'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "ox") ? [
      contains(["file", "s3"], server.ox_store) || (can(var.servers[server.ox_store]) ? contains(var.servers[server.ox_store].roles, "object_store") : false)
    ] : [] ]))
    error_message = "The 'ox_store' must targets an 'object_store' server, or 'file' or 's3'"
  }
  validation {
    # If server has role 'idp' it must have 'idp_flavor'
    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "idp") ? [
      server.idp_flavor != null
    ] : [] ]))
    error_message = "With role 'object_store' the 'object_store_flavor' attribute is required."
  }
# Will be checked in the wireguard variable to avoid cycling
#  validation {
#    # If server has role 'wireguard' the 'wg_address' must be in range of var.wireguard.subnet
#    condition = alltrue(flatten([for name, server in var.servers : contains(server.roles, "wireguard") ? [
#      can(cidrcontains(var.wireguard.subnet, server.wg_address)) ? cidrcontains(var.wireguard.subnet, server.wg_address) : false
#    ] : [ ] ]))
#    error_message = "The 'wg_address' must be in the range of var.wireguard.subnet."
#  }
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
    params       = string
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
  default = {users = {}, subnet = null}
  validation {
    # Le subnet a une tête de subnet
    condition = var.wireguard.subnet != null ? can(cidrhost(var.wireguard.subnet, 0)) : true
    error_message = "The subnet should be CIDR subnet."
  }
  validation {
    # L'adresse du user est dans le subnet
    condition = alltrue([ for name, user in var.wireguard.users:
      cidrcontains(var.wireguard.subnet, user.allowed_ips)
    ])
    error_message = "The allowed_ips of each user must be within the subnet."
  }
  validation {
    # Each wireguard server's wg_address must lie within the subnet
    condition = alltrue(flatten([ for name, server in var.servers : contains(server.roles, "wireguard") ? [
      cidrcontains(var.wireguard.subnet, server.wg_address)
    ] : [] ]))
    error_message = "The 'wg_address' of every 'wireguard' server must be in the range of the var.wireguard_subnet."
  }
  validation {
    condition = length(flatten([
      [ for name, server in var.servers: contains(server.roles, "wireguard") ? [ split("/", server.wg_address)[0] ] : [] ],
      [ for name, user   in var.wireguard.users:     split("/", user.allowed_ips)[0]  ]
    ])) == length(distinct(flatten([
      [ for name, server in var.servers: contains(server.roles, "wireguard") ? [ split("/", server.wg_address)[0] ] : [] ],
      [ for name, user   in var.wireguard.users:     split("/", user.allowed_ips)[0]  ]
    ])))
    error_message = "There must be unicity of address for each wireguard user and each wireguard server."
  }
}

variable "postfix_global_out_spf" {
  description = "Optional global SPF IP to append to _spf.tech (e.g. 138.195.193.100)"
  type        = string
  default     = ""
}
