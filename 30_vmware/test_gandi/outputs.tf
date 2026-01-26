output "domain" {
  value = var.domain
}

output "test_null_id" {
  description = "ID of the null_resource that executed the API call"
  value       = null_resource.gandi_test_txt.id
}
