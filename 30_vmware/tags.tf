resource "vsphere_tag_category" "dimail" {
  name             = var.env.name
  cardinality      = "MULTIPLE"
  associable_types = ["VirtualMachine"]
}

resource "vsphere_tag" "role" {
  for_each    = toset(concat(tolist(local.roles), [var.env.name, "mecol"]))
  name        = each.key
  category_id = vsphere_tag_category.dimail.id
}

