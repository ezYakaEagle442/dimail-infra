# Adresse IP privée sur les machines OVH

Pendant le boot de la machine, les interfaces sont configurées par netplan.

Pour des raisons incompréhensibles, les adresses supplémentaires liées au réseau
privé ne montent pas toutes seules.

Il faut:
- regarder le nom de la nouvelle interface et son adresse mac `ip a l`, souvent, c'est `ens7`
- éditer le fichier /etc/netplan/50-cloud-init.yaml
- ajouter une interface (en plus de celle déjà configurée, souvent `ens3`), par exemple:
```
        ens7:
          dhcp4: true
          match:
            macaddress: fa:16:3e:67:00:c8
          mtu: 1500
          set-name: ens7
          dhcp4-overrides:
            use-dns: false
            use-routes: false
```
- reboot
