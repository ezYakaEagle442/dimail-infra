# Exécuter un cluster de développement en local
Ce type d'installation ne doit pas être utilisé en production sans subir de gros ajustements: 
- tous les certificats sont auto-signés et la CA root n'est pas du tout privée
- le réseau entre les VMs est totalement ouvert
- tous les secrets sont en clair dans la source

## Dépendances
open-tofu (tested with 1.9)
libvirt
make
ansible
cdrkit
nushell

11Go de RAM
20Go d'espace disque.

## Pas à pas
### Fournir une clé publique ssh
Choisissez (ou générez) une clé ssh, et placez la clé publique dans `30_libvirt/ssh_key.pub`
Cette clé sera provisionnée sur les VMs, assurez vous qu'elle permette un login sans mot de passe

### Téléchargez l'image Debian Cloud
- [debian cloud image](http://cloud.debian.org/images/cloud/bookworm/20250530-2128/debian-12-generic-amd64-20250530-2128.qcow2) et disposez la dans `30_libvirt/debian-bookworm.qcow2`
- Redimensionnez l'image à 25Go: `qemu-img resize 30_libvirt/debian-bookworm.qcow2 25G`

### Instancier les machines virtuelles (domaines libvirt) 
Commandes, pas à pas:
```
source 30_libvirt/env
make init
make apply
# les VMs sont créées lors de cette étape
# debian a besoin d'un peu de temps pour finir son initialisation
# il convient d'attendre un peu avant de passer à la suite (2 minutes max)
```

### Configurer les noms du cluster sur votre machine
Cette étape permet d'accéder aux machines avec des noms de domaines.
Par défaut cette installation occupe le namespace example.com
2 méthodes sont fournies:
- /etc/hosts
- /etc/resolv.conf

Choisissez votre préférée.

#### Méthode /etc/hosts
Ajouter ces lignes à la fin du fichier /etc/hosts

```
# DIMAIL local development cluster:
192.168.100.10 main main.libvirt.example.com main.priv.libvirt.example.com webmail.testing.libvirt.example.com api.libvirt.example.com oidc.tech.example.com imap.tech.example.com smtp.tech.example.com virtox8.ox8.libvirt.example.com auth.apps.libvirt.example.com
192.168.100.20 backup backup.libvirt.example.com backup.priv.libvirt.example.com
192.168.100.30 monitor monitor.libvirt.example.com monitor.priv.libvirt.example.com
```

#### Méthode alternative /etc/resolv.conf
En première position, placez 192.168.122.10, pour qu'il réponde avant les autres pour les questions portant sur la zone example.com
Conservez vos resolvers habituels, lorsque vous arrêterez ce cluster, ils pourraient vous manquer.

### Rouler l'installation des composants
```
cd 40-ansible
ansible-playbook playbook.yml
```
Toute l'installation est prise en change par le playbook ansible disposé dans `40_ansible/playbook.yml`
Quelques détails pratiques:
- toutes les variables nécessaires au déroulement de ce playbook sont incluses dans `30_libvirt/ansible/`
- vous pouvez lancer tout ou partie de ces jobs en exploitant les tags (voir TAGS.md)
- évidemment, si vous lancer le playbook dans le désordre, certaines choses vont mal se passer.

## Accéder à son cluster local
Avant d'accéder au cluster il faut provisionner par API au moins un domaine.

### Se connecter à l'API
Cloner le repository [dimail-api](https://gitlab.mim-libre.fr/dimail/dimail-api) quelque part (disons `$DIMAIL_API`)
```
git clone git@gitlab.mim-libre.fr:dimail/dimail-api.git
```

Puis, lancez nushell et démarrez le client

```
nu
source 30_libvirt/api_env.nu
use $DIMAIL_API/tools/client_nushell/client.nu
```

Le client doit s'initialiser silencieusement, et ces commandes deviennent possibles:
```
client post domains testing.libvirt.example.com --delivery virtual --features=["mailbox", "webmail"] --context_name="testing"
client post domains fix testing.libvirt.example.com
client post mailboxes testing.libvirt.example.com example example mailbox "Example Mailbox"
```

La commande `client post mailboxes` vous retourne un utilisateur et un mot de passe, conservez les pour vous logguer dans le webmail

### Accès au webmail
Dans votre navigateur: https://webmail.testing.libvirt.example.com avec les identifiants récupérés à l'étape précédente

## Customisation de la plateforme de développement
### Changer l'adresse de sous-réseau libvirt
Le préfixe de réseau est placé dans `30_libvirt/variable.tf`, et doit décrire les 24 premiers bits de l'adresse. Le réseau instancié sera toujours en /24, car c'est écrit en dur dans le code.
Dans le cas d'un changement d'adresse, veillez à rester alignés dans /etc/hosts si c'est la méthode que vous avez retenue.
### Changer les VMs (taille, répartition des roles)
Dans le même fichier `30_libvirt/variable.tf`, la variable hosts décrit l'architecture souhaitée du cluster. De façon peu surprenante, l'attribution des rôles de chaque machine se configure dans la propriété `roles`, et peut être modifiée à loisir.
Il est également possible d'instancier plus ou moins de machines, pour voir comment la couche ansible s'adapte. Il n'existe aucune contrainte de nom de machine, ce sont les rôles qui décident d'absolument tous les déploiements. Les rôles sont documentés dans ROLES.md.
Le champ adresse contient les 8 derniers bits de l'adresse de la machine. 
