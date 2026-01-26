// Use a simple local-exec against the LiveDNS API with Bearer auth
// The token format `Authorization: Bearer <token>` worked in your curl tests.

resource "null_resource" "gandi_test_txt" {
  triggers = {
    value  = timestamp()
    domain = var.domain
    token  = var.gandi_personal_access_token
  }

  provisioner "local-exec" {
    interpreter = ["/bin/sh", "-c"]
    command = <<EOT
curl -s -X PUT "https://api.gandi.net/v5/livedns/domains/${self.triggers.domain}/records/tf-test/TXT" \
  -H "Authorization: Bearer ${self.triggers.token}" \
  -H "Content-Type: application/json" \
  -d '{"rrset_values":["tf-test-${timestamp()}"],"rrset_ttl":${var.ttl}}' | jq .
EOT
  }

  # ensure record is removed on destroy
  provisioner "local-exec" {
    when        = destroy
    interpreter = ["/bin/sh", "-c"]
    command = <<EOT
curl -s -X DELETE "https://api.gandi.net/v5/livedns/domains/${self.triggers.domain}/records/tf-test/TXT" \
  -H "Authorization: Bearer ${self.triggers.token}" || true
EOT
  }
}

output "test_exec_result" {
  value = null_resource.gandi_test_txt.*.triggers
}
