resource "vsphere_tag_category" "terraform" {
  name        = "Terraform"
  cardinality = "MULTIPLE"
  associable_types = ["VirtualMachine"]
}

resource "vsphere_tag" "bastion" {
  name        = "bastion"
  category_id = vsphere_tag_category.terraform.id
}
resource "vsphere_tag" "backup" {
  name        = "backup"
  category_id = vsphere_tag_category.terraform.id
}
resource "vsphere_tag" "kube" {
  name        = "kube"
  category_id = vsphere_tag_category.terraform.id
}
resource "vsphere_tag" "worker" {
  name        = "worker"
  category_id = vsphere_tag_category.terraform.id
}
resource "vsphere_tag" "main" {
  name        = "main"
  category_id = vsphere_tag_category.terraform.id
}
resource "vsphere_tag" "monitor" {
  name        = "monitor"
  category_id = vsphere_tag_category.terraform.id
}
resource "vsphere_tag" "prod" {
  name        = "prod"
  category_id = vsphere_tag_category.terraform.id
}
resource "vsphere_tag" "vmware" {
  name        = "vmware"
  category_id = vsphere_tag_category.terraform.id
}