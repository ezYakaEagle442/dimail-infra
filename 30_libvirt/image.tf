// fetch the debian bookworm release image from their mirrors
resource "libvirt_volume" "os_image" {
  for_each = var.servers
  name = "os_image_${each.key}"
  pool = "default"
  source = "debian-bookworm.qcow2"
  format = "qcow2"
}

// Use CloudInit ISO to add ssh-key to the instance
resource "libvirt_cloudinit_disk" "commoninit" {
  for_each = var.servers
  name = "${each.key}-init.iso"
  pool = "default"
  user_data      = data.template_cloudinit_config.config[each.key].rendered
  network_config = data.template_file.network_config[each.key].rendered
}

data "template_file" "user_data" {
  for_each = var.servers
  template = file("${path.module}/cloud_init.cfg.tpl")
  vars = {
    hostname = each.key
    fqdn = "${each.key}.example.com"
    public_key = file("${path.module}/ssh_key.pub")
  }
}

data "template_cloudinit_config" "config" {
  for_each = var.servers
  gzip = false
  base64_encode = false
  part {
    filename = "init.cfg"
    content_type = "text/cloud-config"
    content = "${data.template_file.user_data[each.key].rendered}"
  }
}

data "template_file" "network_config" {
  for_each = var.servers
  template = file("${path.module}/network_static.cfg.tpl")
  vars = {
    cidr = "${cidrhost(var.network_range, each.value.private_ip_num)}/24"
    gateway = cidrhost(var.network_range, 1) 
  }
}
