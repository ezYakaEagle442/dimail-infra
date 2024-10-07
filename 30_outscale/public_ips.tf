# Add public_ip by creating resource and entry in local.public_ips
# note that a public ip is automagically linked to a server when it shares its name

resource "outscale_public_ip" "main" {
  lifecycle {
    prevent_destroy = true
  }
}
resource "outscale_public_ip" "ldap" {
  lifecycle {
    prevent_destroy = true
  }
}
resource "outscale_public_ip" "backup" {
  lifecycle {
    prevent_destroy = true
  }
}
resource "outscale_public_ip" "monitor" {
  lifecycle {
    prevent_destroy = true
  }
}
resource "outscale_public_ip" "bastion_main" {
  lifecycle {
    prevent_destroy = true
  }
}
resource "outscale_public_ip" "bastion_backup" {
  lifecycle {
    prevent_destroy = true
  }
}
resource "outscale_public_ip" "webmail_imap" {
  lifecycle {
    prevent_destroy = true
  }
}

resource "outscale_public_ip" "k8s" {
  lifecycle {
    prevent_destroy = true
  }
}

locals {
  public_ips = {
    "bastion1" : outscale_public_ip.bastion_main
    "bastion2" : outscale_public_ip.bastion_backup
    "main" : outscale_public_ip.main
    "ldap" : outscale_public_ip.ldap
    "backup" : outscale_public_ip.backup
    "monitor" : outscale_public_ip.monitor
    "webmail-imap" : outscale_public_ip.webmail_imap
    "k8s" : outscale_public_ip.k8s
  }
}

resource "outscale_public_ip_link" "public_ip_link" {
  for_each  = toset(keys(var.servers))
  vm_id     = outscale_vm.hosts[each.value].id
  public_ip = local.public_ips[each.value].public_ip
}
