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
2. [Arborescence du Projet](#arborescence-du-projet)
3. [Accès et Configuration](#accès-et-configuration)
4. [Déploiement et Configuration](#déploiement-et-configuration)
   1. [Déploiement Terraform](#déploiement-terraform)
   2. [Installation et Configuration Ansible](#installation-et-configuration-ansible)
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

## Environnements

Nous recommandons d'avoir un fichier de variables d'environnement pour chacune de
vos plateformes (par exemple une plateforme de dev pour tester et une plateforme de
production, et donc un fichier `.env-dev` et un fichier `.env-prod`.

Pour se positionner dans l'environnement de développement :
- Lancer `. .env-dev` puis `make init`

Pour se positionner dans l'environnement de production :
- Lancer `. .env-prod` puis `make init`


## Liens Utiles

### Autres éléments de documentation

- [Description des rôles Ansible](./ROLES.md)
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
