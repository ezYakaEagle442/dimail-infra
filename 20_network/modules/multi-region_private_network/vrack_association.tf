# data "ovh_cloud_project_regions" "regions" {
#   service_name    = var.ovh_public_cloud_project_id
#   has_services_up = ["network"]
# }

# # resource "ovh_vrack_cloudproject" "vcp" {
# #   service_name = "12345"
# #   project_id   = "67890"
# # }

# data "ovh_cloud_project_vrack" "vrack" {
#   service_name = var.ovh_public_cloud_project_id
# }
