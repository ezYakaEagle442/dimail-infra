## Installer wireguard

```bash
apt install wireguard
```

## Produire la clef privée

```bash
wg genkey
```

## Produire la clef publique

```bash
echo "privkey" | wg pubkey
```

## Créer le fichier de config /etc/wireguard/wg0.conf

```ini
[Interface]
PrivateKey = <privkey>
# PublicKey = <pubkey>
ListenPort = 51820
Address = <ton adresse dans 172.16.1.0/24>

[Peer]
PublicKey = XNd/N4PL3b3kgVvavCUiIj3/85LjCMBxMl7yd2F96GE=
EndPoint = 51.158.171.39:51820
AllowedIps = 172.16.1.1/32,185.21.195.138/32
```

## Monter la connexion

```bash
wg-quick up wg0
```

## Ajouter dans systemctl

```bash
systemctl enable wg-quick@wg0.service
```

