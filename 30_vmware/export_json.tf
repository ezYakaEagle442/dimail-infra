// Export per-VM JSON metadata files for consumption by inventory scripts
// Writes files to generated-json/<vm-name>.json using the computed local.vmware_metadata

resource "local_file" "vm_metadata" {
  for_each = var.servers

  filename = "${path.module}/generated-json/${each.key}.json"
  # Use jsonencode so the file is valid JSON. Pretty-print is not required,
  # but can be achieved via external tooling if desired.
  content  = jsonencode(merge(
    local.vmware_metadata[each.key],
    {
      "vsphere_tags" : concat(
        [for role in each.value.roles : vsphere_tag.role[role].name],
        contains(each.value.roles, "api_server") && trimspace(var.external_in_mx) != "" && trimspace(var.external_in_mx_prio) != "" ? [vsphere_tag.feature["external_in_mx_set"].name, vsphere_tag.feature["external_in_mx_prio_set"].name] : []
      ),
      "vsphere_custom_attributes" : merge(
        { for role in each.value.roles : vsphere_custom_attribute.role[role].name => var.env.name },
        contains(each.value.roles, "api_server") && trimspace(var.external_in_mx) != "" && trimspace(var.external_in_mx_prio) != "" ? {
          (vsphere_custom_attribute.external_in_mx.name)      = var.external_in_mx,
          (vsphere_custom_attribute.external_in_mx_prio.name) = var.external_in_mx_prio,
        } : {}
      )
    }
  ))

  # ensure a stable file mode
  file_permission = "0644"
}
