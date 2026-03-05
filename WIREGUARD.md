# Wireguard configuration
In order to use Wireguard on your platform, you need at least one wireguard host.
You can achieve this by providing the `wireguard` role to your instance in your architecture file.
Adding this role to an existing machine will break since keys provisionning relies on first machine startup (cloudinit), destroy/create instance is mandatory.
`wireguard` and `bastion` roles are not mutually exclusive, but they can work on different hosts.
When at least one `wireguard` host is present, ssh bastion stops listening 0.0.0.0/0 and listens only to `wireguard` hosts.

https://www.wireguard.com/quickstart/ gives indications on how to generate public/private keys.

## Architecture configuration
You can declare your wireguard peers here:
```
wireguard_users = {
  john_computer1 = {
    allowed_ips = "10.199.0.2/32",
    public_key = "johnscomputerbase64pubkey=",
  },
  hoster_router = {
    allowed_ips = "10.199.0.3/32",
    public_key = "hostersrouterbase64pubkey=",
  },
}
```

These peers will be transmitted through userdata (see common/userdata.tf for precise insight).

At the moment, the 10.199.0.0/24 network is statically allocated for wireguard and is only known from `wireguard` hosts internally.

## Client Configuration
### Retrieve server public key
For ease, each server public key is also available in tofu state in `data.http.wireguard_public_key`.
For example, with a `wg1` hostname in outscale provider:
```
cd 30_outscale
tofu state show 'data.http.wireguard_public_key["wg1"]'
```

### Peer configuration hints
Server endpoint: `wireguard_hostname.host_domain:51820`
Allowed ips: list of your bastions ips and 10.199.0.0/24
IP parameters: accordingly to your architecture configuration (with no routes, allowed ips will do)
