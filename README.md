# Dimail-infra

This repository contains devops code for DIMAIL, the emailing and groupware
solution deployes by french DINUM (direction interministérielle du numérique)

This code is useable on:
- OVH public cloud
- Outscale (public and secnumcloud)
- Scaleway (work in progress)
- Proxmox (work in progress)
- Libvirt for development purpose only
- Premise with manual inventory for ansible

Main folders are:
- [30_vms](./30_vms/) - OVH tofu stack
- [30_outscale](./30_outscale/) - Outscale tofu stack
- [30_scaleway](./30_scaleway/) - Scaleway tofu stack
- [30_proxmox](./30_proxmox/) - Proxmox tofu stack
- [30_libvirt](./30_libvirt/) - small dev tofu stack, not intended for production
- [40_ansible](./40_ansible/) - ansible configuration and maintenance automation code
- [docs](./docs/) - documentation
- [tools](./tools/) - Some misc tools for the project.

## SOMMAIRE

1. [Introduction](#introduction)
1. [Description](#description)
2. [Arborescence du Projet](#arborescence-du-projet)
3. [Accès et Configuration](#accès-et-configuration)
4. [Déploiement et Configuration](#déploiement-et-configuration)
   1. [Déploiement Terraform](#déploiement-terraform)
   2. [Installation et Configuration Ansible](#installation-et-configuration-ansible)
   3. [Installation locale libvirt](#installation-locale-libvirt)
5. [Environnements](#environnements)
6. [Liens Utiles](#liens-utiles)

## Introduction

The platform deployed by dimail-infra is based on the following free software:
- Debian, as the operating system for all machines.
- Postfix, for mail transport: this is the benchmark software in the
  field, under a free license, widely used by all players in the
  network.
- Dovecot, for mailbox management and authentication: one of the
  leading implementations of IMAP protocols; we use the
  free version, but the platform could be compatible with Dovecot pro.
- Opendkim, for email signing: emails sent by dimail-infra all have a
  DKIM signature.
- Amavis and SpamAssassin, for email filtering.
- MariaDB, for the database engine.
- Nagios, Prometheus, and Perses for supervision and load monitoring.
- Nginx, for the web server.
- Certbot, for SSL certificate management.
- Open-Xchange, for webmail: a free software suite dedicated to
  collaborative messaging on Linux, including features such as
  email, calendar, and virtual disk management.

This project uses Opentofu to automate infrastructure deployment and
Ansible to deploy and configure the infrastructure required for the platform.

## Description de la solution

The platform installed by `dimail-infra` offers a complete messaging system
(mailbox management, IMAP exposure for users of heavy clients
such as Thunderbird or K9Mail on mobile phones) with a REST API that allows the
creation of domain names, mailboxes, and aliases. The API controlling the platform
is provided separately, also as free software, in the
[dimail-api](https://gitlab.mim-libre.fr/dimail/dimail-api) project.

The code made available in `dimail-infra` allows:
- automatic deployment of the hardware infrastructure (based on the services
  OVH Public Cloud or Outscale services, with plans to extend to other cloud service providers
  )
- Installation and updating of all services implemented with
  Ansible

To function, this code requires:
- The creation of a configuration repository that contains all the secrets
  corresponding to your platform (a template is provided by
  [dimail-infra-template](https://gitlab.mim-libre.fr/dimail/dimail-infra-template), which
  we suggest you use as a basis for creating your own configuration repository
  )
- the creation of a file containing the environment variables needed to
  connect to the systems you are deploying.


The `dimail-infra` solution is (in principle) of interest to the following audiences:
- The DINUM teams in charge of the messaging platform (obviously, this is
  why it was originally created).
- Any public authority that has its own IT teams and
  wishes to host an email platform, either on a public cloud provider
  or on its own infrastructure.
- Any company or association that wishes to set up an email solution
  independent of the usual major providers, for example to guarantee
  its independence from these platforms.
- Any individual who might find it interesting, including students and aspiring IT professionals
  :)

If you intend to reuse our work to send emails, we aim to help you as much as we can.
We do not intend to:

We do not plan to:
- adapt the system to American, Russian, or Chinese cloud providers, because
  the whole aim of the project is to be able to move away from providers with a virtual monopoly and
  to comply with sovereignty and security constraints for French public services
- integrate proprietary software requiring licenses (for example, replacing
  MariaDB with Oracle)

## Access and documentation

> Documentation on acceses is [here](./docs/admin/docs/access)

## Déploiement et Configuration

### Déploiement Opentofu

- **Init**: `make init`
- **Plan**: `make plan`
- **Apply**: `make apply`
- **Autres Commandes**: `make check` checks environment, every operation launch it for you.
- **Tests**: `make test` runs some tests on the ansible stack

### Install and configuration of your computer and environment
see ONBOARDING.md

### Installation locale libvirt
A local dev environment is provided to discover the solution in `30_libvirt`.
See `LAB_QUICKSTART.md` for instructions.

## Environnements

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
- reboot

## Dig deeper

### Other elements of configuration
- [Server roles - ansible groups](./ROLES.md)
- [Ansible tags](./TAGS.md)

### Open-Xchange useful documentation
- https://documentation.open-xchange.com/
- [scalability - tutorial for 10k users](https://oxpedia.org/wiki/index.php?title=OX_HE_Tutorial_10K)
- [scalability - tutorial for 100K users](https://oxpedia.org/wiki/index.php?title=AppSuite:OX_Tutorial_100K#Tutorial:_High_Available_OX_AppSuite_Setup_for_up_to_100.000_users)

### Some good links
- [Mail tester](https://www.mail-tester.com/)
