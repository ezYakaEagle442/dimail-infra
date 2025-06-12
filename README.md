# Dimail-infra

Vous trouverez ici le code de déploiement automatique de la solution de
messagerie de la Suite Numérique développée par le DINUM.

La solution est actuellement utilisable:
- sur du cloud public OVH (le code opentofu nécessaire est dans les
  repertoires **10_backend_ovh**, **20_network** et **30_vms**)
- ou sur du cloud Outscale (le code opentofu nécessaire est dans le
  répertoire **30_outscale**)
- ou sur une infrastructure déployée par vos outils, et documentée sous
  forme d'un inventaire pour ansible.

Le répertoire **40_ansible** contient le code ansible qui déploie la
solution logicielle sur votre infrastructure.

Ce projet est le fruit du travail de la DINUM pour automatiser la gestion de
se plateforme de messagerie. Il est mis à disposition en logiciel libre. Les
contributions sont les bienvenues, en particulier si elles visent:
- à rendre le système compatible avec d'autres infrastructures (on aimerait
  bien ProxMox, VMware, Scaleway, etc)
- à renforcer la modularité du code
- à documenter pour aider les prochains à déployer et faire vivre la solution.

## SOMMAIRE

1. [Introduction](#introduction)
1. [Description de la solution](#description-de-la-solution)
2. [Arborescence du Projet](#arborescence-du-projet)
3. [Accès et Configuration](#accès-et-configuration)
4. [Déploiement et Configuration](#déploiement-et-configuration)
   1. [Déploiement Terraform](#déploiement-terraform)
   2. [Installation et Configuration Ansible](#installation-et-configuration-ansible)
   3. [Installation locale libvirt](#installation-locale-libvirt)
5. [Environnements](#environnements)
6. [Liens Utiles](#liens-utiles)

## Introduction

La plateforme déployée par dimail-infra s'appuie sur les logiciels libres suivants:
- Debian, comme système d'exploitation de l'ensemble des machines.
- Postfix, pour le transport de mail: c'est le logiciel de référence dans le
  domaine, sous licence libre, largement utilisé par tous les acteurs du
  réseau.
- Dovecot, pour la gestion des boîtes mail et de l'authentification: une des
  implémentations de référence du protocoles autour d'IMAP, nous utilisons la
  version libre, mais la plateforme pourrait être compatible avec Dovecot pro.
- Opendkim, pour la signature des mails: les e-mails émis par dimail-infra ont
  tous une signature DKIM.
- Amavis et SpamAssassin, pour le filtrage des mails.
- MariaDB, pour le moteur de bases de données.
- Nagios, Prometheus et Perses pour la supervision et le suivi de charge.
- Nginx, pour le serveur Web.
- Certbot, pour la gestion des certificats SSL.
- Open-Xchange, pour le webmail: une suite logicielle libre dédiée à la
  messagerie collaborative sous Linux, incluant des fonctionnalités telles que
  la gestion des e-mails, des calendriers et des disques virtuels.

Ce projet utilise Opentofu pour automatiser le déploiement d'infrastructure et
Ansible pour déployer et configurer l'infrastructure nécessaire à la plateforme.

## Description de la solution

La plateforme installée par `dimail-infra` offre un système de messagerie complet
(gestion des boîtes mail, exposition en IMAP pour les utilisateurs de clients lourds
comme Thunderbird ou K9Mail sur téléphone mobile) avec une API REST qui permet la
création de noms domaines, de boîtes mail, et d'alias. L'API pilotant la plateforme
est fournie séparément, également en logiciel libre, dans le projet
[dimail-api](https://gitlab.mim-libre.fr/dimail/dimail-api).

Le code mis à disposition dans `dimail-infra` permet:
- le déploiement automatique de l'infrastructure matérielle (sur la base des services
  d'OVH Public Cloud, ou d'Outscale, avec vocation à être étendu à d'autres fournisseurs
  de services cloud)
- l'installation et la mise à jour de l'ensemble des services mis en oeuvre avec
  Ansible

Pour fonctionner, ce code suppose:
- la mise en place d'un dépôt de configuration qui reprend l'ensemble des secrets
  correspondants à votre plateforme (un modèle type est fourni par
  [dimail-infra-template](https://gitlab.mim-libre.fr/dimail/dimail-infra-template) que
  nous vous suggérons de prendre comme base pour créer votre propre dépôt de
  configuration)
- la création d'un fichier regroupant les variables d'environnement nécessaires pour
  se connecter aux systèmes que vous déployez.

La solution `dimail-infra` intéresse (a priori) les publics suivants:
- Les équipes de la DINUM en charge de la plateforme de messagerie (évidemment, c'est
  pour ça que ça a été fabriqué au départ).
- Toute collectivité publique qui dispose de ses propres équipes informatiques et
  qui souhaite héberger une plateforme de messagerie, ou bien sur un fournisseur
  de cloud public, ou bien sur ses propres infrastructures.
- Toute entreprise, ou association, qui souhaite mettre en place une solution de
  messagerie indépendante des grands fournisseurs habituels, par exemple pour garantir
  son indépendance de ces plateformes.
- Tout particulier que ça peut amuser, y compris les étudiants et les informaticiens
  en devenir :)

Si vous avez pour ambition de ré-utiliser notre travail pour faire du mail, nous avons
pour ambition de vous aider autant qu'on pourra.

Ce que nous n'avons pas prévu de faire:
- adapter le système à l'utilisation de LDAP (par exemple pour le connecter à un Active
  Directory): on a essayé, et le code est encore disponible, mais le résultat est très
  décevant : Postfix et Dovecot intéragissent bien avec LDAP, mais la création de compte
  dans Open-Xchange via LDAP ne fonctionne pas, donc de toutes façons quand un utilisateur
  est ajouté dans LDAP, il faut lui créer un compte dans Open-Xchange... C'est plus simple
  de faire appel à l'API pour créer un compte cohérent sur l'ensemble de la plateforme.
- adapter le système aux fournisseurs de cloud américains, russes ou chinois, parce que
  toute l'ambition du projet est de pouvoir sortir des fournisseurs en quasi monopole et
  de respecter des contraintes de souveraineté et de sécurité pour les services publics
  français
- intégrer des logiciels propriétaires exigeants de licences (par exemple remplacer
  MariaDB par Oracle)

## Arborescence du Projet

- **Éléments d'infrastructure OVH public cloud**
  - **10_backend_ovh**: Déploiement du backend Terraform pour une infrastructure
    hébergée par OVH (S3 bucket).
  - **20_network**: Éléments réseau "durables" sur une infradtructure OVH (adresses IPs, A record dans le DNS).
  - **30_vms**: Infrastructure réseau et machines chez OVH.
- **Éléments d'infrastructure Outscale**
  - **30_outscale**: Infrastructure as code pour un hébergement Outscale
- **Éléments communs**
  - **40_ansible_single**: Installation et configuration de la plateforme avec Ansible.
  - **Makefile**: Commandes Opentofu selon l'environnement sourcé.
  - **.editorconfig**: Configuration pour l'édition des fichiers du repo.

## Accès et Configuration

> La documentation sur les accès est [ici](./docs/admin/docs/access)

## Déploiement et Configuration

### Déploiement Opentofu

- **Init**: `make init`
- **Plan**: `make plan`
- **Apply**: (cas OVH)
  - `make apply_backend`
  - `make apply_network`
  - `make apply_vms`
- **Apply**: (cas Outscale)
  - `make apply`
- **Autres Commandes**: `make check` vérifie l'environnement avant toute opération.

### Installation et Configuration Ansible

Utilisez le dossier `40_ansible` pour lancer les playbooks Ansible :

```bash
# Il est important de noter que, pour lancer le playbook Ansible, il faut un plan Opentofu à jour.
ansible-playbook playbook.yml
```

### Installation locale libvirt

Un environnement de développement est fourni dans `30_libvirt`.
Pour l'utiliser référez-vous au guide `LAB_QUISTART.md`
## Environnements

Nous recommandons d'avoir un fichier de variables d'environnement pour chacune de
vos plateformes (par exemple une plateforme de dev pour tester et une plateforme de
production, et donc un fichier `.env-dev` et un fichier `.env-prod`.

Pour se positionner dans l'environnement de développement :
- Lancer `. .env-dev` puis `make init`

Pour se positionner dans l'environnement de production :
- Lancer `. .env-prod` puis `make init`

Exemple type d'un fichier d'environnement:

```bash
# Le nom de l'environnement
export DIMAIL_ENV=maprod
# Le type de hosting utilisé : ovh, outscale ou une valeur quelconque
# pour un environnement piloté autrement
export DIMAIL_HOSTING=outscale
# Le type d'environnement : dev ou prod (modifiera le prompt des machines
# pour identifier la production)
export DIMAIL_ENVTYPE=prod

# Chemin vers le dépôt de configuration
export DIMAIL_CONFIG_PATH=/home/myself/full/path/to/my/mail-infra-config

# Credentials pour modifier les zones DNS hébergées par OVH Public Cloud
# (utilisé par le code OpenTofu dans l'hébergement OVH *et* dans
# l'hébergement Outscale), également utilisé pour déployer les infrastructures
# chez OVH (cas DIMAIL_HOSTING sur "ovh")
export OVH_APPLICATION_KEY="<secret>"
export OVH_APPLICATION_SECRET="<secret>"
export OVH_CONSUMER_KEY="<secret>"

# Credentials utilisés pour le bucket S3 qui contiendra l'état OpenTofu
export AWS_ACCESS_KEY_ID="<secret>"
export AWS_SECRET_ACCESS_KEY="<secret>"

# Credentials utilisés pour piloter le déploiement des infrastructures
# chez Outscale (cas DIMAIL_HOSTING configuré sur "outscale")
export OUTSCALE_ACCESSKEYID="<secret>"
export OUTSCALE_SECRETKEYID="<secret>"
# Region Outscale, par exemple "cloudgouv-eu-west-1"
export OUTSCALE_REGION="<region outscale>"

# Configuration pour OpenStack (cas DIMAIL_HOSTING sur "ovh")
export OS_AUTH_URL="https://auth.cloud.ovh.net/v3/"
export OS_USERNAME="user-<secret>"
export OS_PASSWORD="<secret>"
export OS_PROJECT_DOMAIN_NAME="Default"
export OS_USER_DOMAIN_NAME="Default"
export OS_PROJECT_ID="<secret>"
export OS_PROJECT_NAME="<secret>"
# Les deux régions OVH où l'infrastructure doit être déployée
# par exemple: GRA7,SBG6
export OS_REGION_NAME="<regions>"

. .env.common
```

## Adresse IP privée sur les machines OVH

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
- rebooter

## Liens Utiles

### Autres éléments de documentation

- [Description des groupes Ansible (rôles des machines)](./ROLES.md)
- [Description des tags Ansible](./TAGS.md)

### Liens pratiques pour l'infra :
- [OVH Cloud](https://www.ovh.com/manager/#/hub)
- [OVH Horizon (Openstack)](https://horizon.cloud.ovh.net/auth/login/)
- [Doc Terraform OVH](https://registry.terraform.io/providers/ovh/ovh/latest/docs)
- [Doc Terraform Openstack](https://registry.terraform.io/providers/terraform-provider-openstack/openstack/latest/docs?ref=breadnet.co.uk)

### Documentation Open-Xchange :

- [Documentation technique des process OX](https://documentation.open-xchange.com/)
- [Tutoriel pour construire une architecture OX single server sur Debian 10](https://oxpedia.org/wiki/index.php?title=AppSuite:Open-Xchange_Installation_Guide_for_Debian_10.0)
- [Tutoriel pour construire une architecture OX pour 10K users](https://oxpedia.org/wiki/index.php?title=OX_HE_Tutorial_10K)
- [Tutoriel pour construire une architecture pour 100K users](https://oxpedia.org/wiki/index.php?title=AppSuite:OX_Tutorial_100K#Tutorial:_High_Available_OX_AppSuite_Setup_for_up_to_100.000_users)

### Autres liens utiles :
- [Mail tester (pour tester la note attribuée aux mails envoyés)](https://www.mail-tester.com/)
