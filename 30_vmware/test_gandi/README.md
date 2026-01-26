Test Gandi LiveDNS

Creates a single TXT record in a Gandi LiveDNS zone using a curl-based API call (Bearer auth).

Quick usage

- Export your token so Terraform picks it up automatically:

```bash
export TF_VAR_gandi_personal_access_token="<YOUR_TOKEN>"
```

- Or pass it on the command line:

```bash
cd 30_vmware/test_gandi
terraform init
terraform apply -var='gandi_personal_access_token=<YOUR_TOKEN>' -auto-approve
```

- To remove the test record the module will run a DELETE during `terraform destroy`:

```bash
terraform destroy -var='gandi_personal_access_token=<YOUR_TOKEN>' -auto-approve
```

Notes

- This module uses `curl` with `Authorization: Bearer <token>`; the token must have LiveDNS/domain scopes for the target zone.
- The default domain is `centraleparissaclay.fr`. Change `variable "domain"` or pass `-var 'domain=...'` if needed.
- `jq` is used in the create command for pretty JSON output but is optional.
- If the destroy step cannot find the record, the provider will ignore the delete error.

Security

- Prefer exporting the token as `TF_VAR_gandi_personal_access_token` in your shell rather than embedding it in command history.
