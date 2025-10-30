# Exécuter un cluster de développement en local
Ce type d'installation ne doit pas être utilisé en production sans subir de gros ajustements: 
- tous les certificats sont auto-signés et la CA root n'est pas du tout privée
- le réseau entre les VMs est totalement ouvert
- tous les secrets sont en clair, publics, et très simples

## Dépendances
open-tofu (tested with 1.9)
libvirt
make
ansible
cdrkit
nushell

17Go de RAM
Jusqu'à 75Go d'espace disque (mais plutôt 20 pour une installation typique).

le dépôt https://gitlab.mim-libre.fr/dimail/dimail-infra-template

## Pas à pas
### Fournir une clé publique ssh
Choisissez (ou générez) une clé ssh, et placez la clé publique dans `30_libvirt/ssh_key.pub`
Cette clé sera provisionnée sur les VMs, assurez vous qu'elle permette un login sans mot de passe

### Téléchargez l'image Debian Cloud
- [debian cloud image](http://cloud.debian.org/images/cloud/bookworm/20250530-2128/debian-12-generic-amd64-20250530-2128.qcow2) et disposez la dans `30_libvirt/debian-bookworm.qcow2`
- Redimensionnez l'image à 25Go: `qemu-img resize 30_libvirt/debian-bookworm.qcow2 25G`

### Installez libvirt
Afin de permettre le fonctionnement de terraform, il faut provisionner un pool de stockage `default` accessible à l'utilisateur avec lequel vous allez provisionner les instances.
Si vous souhaitez vous connecter à libvirtd avec une autre URL, modifiez directement la configuration du provider libvirt dans main.tf

```
provider "libvirt" {
  # Configuration du fournisseur libvirt
  uri = "qemu:///system"
}
```

### Instancier les machines virtuelles (domaines libvirt) 
Commandes, pas à pas:
```
cd /path/to/dimail-infra
source /path/to/dimail-infra-template/.env.libvirt 
make init
make apply
# les VMs sont créées lors de cette étape
# debian a besoin d'un peu de temps pour finir son initialisation
# il convient d'attendre un peu avant de passer à la suite (2 minutes max)
```

> Il est important de se trouver à la racine de dimail-infra au moment de l'import du fichier d'environnement dimail-infra-template/.env.libvirt

### Configurer les noms du cluster sur votre machine
Cette étape permet d'accéder aux machines avec des noms de domaines.
Par défaut cette installation occupe le namespace example.com
2 méthodes aux choix sont fournies ci-dessous:
- /etc/hosts
- /etc/resolv.conf

À ce stade, vous devriez pouvoir vous connecter sur les machines en ssh:
 
#### Méthode /etc/hosts
si vous conservez les paramètres réseau par défaut, ajoutez ces lignes à la fin du fichier /etc/hosts
En cas de modification de l'inventaire, il convient d'adapter ces lignes.

```
# DIMAIL local development cluster:
192.168.100.10 main main.libvirt.example.com main.priv.libvirt.example.com webmail.testing.libvirt.example.com api.libvirt.example.com oidc.tech.example.com imap.tech.example.com smtp.tech.example.com virtox8.ox8.libvirt.example.com auth.apps.libvirt.example.com
192.168.100.20 monitor monitor.libvirt.example.com monitor.priv.libvirt.example.com
192.168.100.30 backup backup.libvirt.example.com backup.priv.libvirt.example.com
```

#### Méthode alternative /etc/resolv.conf
En première position, placez 192.168.100.10, pour qu'il réponde avant les autres pour les questions portant sur la zone example.com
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

```
cd 40_ansible
ansible-playbook playbook.yml
```

## Accéder à son cluster local
Le playbook provisionne un premier domaine `testing.libvirt.example.com`.
Vous devriez être capable d'accéder à l'écran de login à l'adresse https://webmail.testing.libvirt.example.com`
Aucun compte utilisateur n'est provisionné, pour ce faire, il faut utiliser l'API.

### Se connecter à l'API
Cloner le repository [dimail-api](https://gitlab.mim-libre.fr/dimail/dimail-api) quelque part (disons `$DIMAIL_API`)
```
git clone git@gitlab.mim-libre.fr:dimail/dimail-api.git
```

Puis, lancez nushell et instanciez le client, et créez une mailbox:

```
$ nu
$ cd $DIMAIL_API/tools/client_nushell/
$ source .env.libvirt.nu
$ use client.nu
$ client post mailboxes testing.libvirt.example.com example example mailbox "Example Mailbox"
```

> le client vient avec une documentation et un cookbook pour vous aider à en appréhender le fonctionnement
> l'api dispose d'une documentation swagger accessible à l'adresse https://api.osprod.dimail1.numerique.gouv.fr

### Accès au webmail
Dans votre navigateur: https://webmail.testing.libvirt.example.com avec les identifiants récupérés à l'étape précédente.

## Customisation de la plateforme de développement
### Changer l'adresse de sous-réseau libvirt
Le préfixe de réseau est placé dans `30_libvirt/variable.tf`, et doit décrire les 24 premiers bits de l'adresse. Le réseau instancié sera toujours en /24, car c'est écrit en dur dans le code.
Dans le cas d'un changement d'adresse, veillez à rester alignés dans /etc/hosts si c'est la méthode que vous avez retenue.
### Changer les VMs (taille, répartition des roles)
Dans le même fichier `30_libvirt/variable.tf`, la variable hosts décrit l'architecture souhaitée du cluster. De façon peu surprenante, l'attribution des rôles de chaque machine se configure dans la propriété `roles`, et peut être modifiée à loisir.
Il est également possible d'instancier plus ou moins de machines, pour voir comment la couche ansible s'adapte. Il n'existe aucune contrainte de nom de machine, ce sont les rôles qui décident d'absolument tous les déploiements. Les rôles sont documentés dans ROLES.md.
Le champ adresse contient les 8 derniers bits de l'adresse de la machine. 
