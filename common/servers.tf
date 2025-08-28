locals {
  # Those locals are to be computed in the provider-specific part.

  # For each server having a public_ip:
  # server_public_ip[<server_name>] = "1.2.3.4"

  # For each server having a private ip (that is, all servers):
  # server_private_ip[<server_name>] = "1.2.3.4"
}
