# Dossier d'Architecture Technique

Messagerie de la Suite Numérique

## Introduction

### Description du système 
La messagerie de la suite numérique est une plateforme de messagerie mettant en œuvre les protocoles et solutions standards libres d'email.  
Les domaines de messagerie hébergés par la plateforme sont provisionnés par leurs propriétaires qui choisissent d'en confier la gestion en configurant les paramètres fournis.  

### Documents de référence
- Plan de reprise d'activité: pra.md
- Procédures d'exploitation: exploitation.md
- Matrice de Flux: voir `/tools/network_matrix_generator`

## Contexte du SI 

### Contexte métier et réglementaire 
Cette plateforme est principalement soumise au RGPD:
- Localisation des données : savoir où sont physiquement stockés les emails (datacenter en UE ?)
- Sous-traitants : l'hébergeur est un sous-traitant au sens du RGPD, ce qui impose un DPA (Data Processing Agreement / contrat de traitement de données)
- Droit à l'effacement : capacité technique à supprimer les données sur demande
- Notification de violation : en cas de fuite, obligation de notifier la CNIL sous 72h

Mais, dans le cadre d'un hébergement par une administration, elle doit également répondre de la doctrine "Cloud au centre" de l'État français poussant vers des solutions qualifiées SecNumCloud (référentiel ANSSI)

### Nature et sensibilité des données traitées 
La plateforme permet d'assurer l'hébergement de domaines de messagerie pour le compte de tiers (entreprises privées, administrations publiques). À ce titre, elle traite les catégories de données suivantes :

- Données d'identification des utilisateurs : nom, prénom, adresse email professionnelle, nécessaires à la gestion des comptes de messagerie
- Données de contenu : corps des messages, pièces jointes et métadonnées associées (expéditeur, destinataire, horodatage, objet) — dont la nature exacte relève de la responsabilité de chaque client hébergé
- Données techniques : logs de connexion, adresses IP, informations d'authentification

En tant qu'hébergeur, la plateforme se positionne comme sous-traitant au sens du RGPD (article 28) vis-à-vis de ses clients, qui restent responsables de traitement pour leurs propres utilisateurs.

Les données hébergées peuvent inclure des informations à caractère professionnel potentiellement sensibles (échanges administratifs, données RH, informations financières, correspondances juridiques), sans pour autant relever des catégories particulières de données au sens de l'article 9 du RGPD (pas de données de santé, biométriques ou relatives aux origines ethniques).

### Hébergement 
La plateforme est conçue pour être déployée sur des infrastructures d'hébergement variées, sélectionnées par le client final en fonction de ses propres contraintes techniques, réglementaires et de souveraineté. La stack de déploiement est agnostique de l'hébergeur sous-jacent.

#### Environnements supportés

La stack est compatible avec deux catégories d'infrastructure :

- **Clouds souverains** (OVH Cloud, Outscale, Scaleway ou équivalents) : option privilégiée pour les clients soumis à des exigences de souveraineté numérique ou visant une qualification SecNumCloud
- **On-premise / datacenter client** (Bare metal, vmware, proxmox, libvirt)  : déploiement dans l'infrastructure propre du client, offrant le contrôle maximal sur la localisation et la sécurité physique des données

#### Responsabilités et traçabilité

Le choix de l'hébergeur relève de la responsabilité du client final. Pour chaque déploiement, celui-ci est tenu de documenter et de communiquer à l'opérateur de la plateforme les informations suivantes : identité de l'hébergeur retenu, localisation géographique des datacenters, et existence d'éventuelles certifications pertinentes (ISO 27001, HDS, SecNumCloud…).

La plateforme ne préjuge pas du niveau de qualification de l'hébergeur retenu, mais impose des **exigences minimales techniques** communes à tous les environnements (détaillées dans la section Sécurité) : chiffrement des données au repos et en transit, cloisonnement réseau, gestion des accès privilégiés.

## Architecture du SI 

### Architecture fonctionnelle 
Le système de déploiement permet d'attribuer des rôles fonctionnels aux différentes instances. Voici un aperçu de ces roles:

- **monitor**: groupe obligatoire, contient une seule machine, qui fait la supervision
- **cert_manager**: la machine qui produit les certificats
- **cert_user**: les machines qui utilisent les certificats
- **webfront**: la machine qui s'occupe du frontal web
- **sql_master**: serveur mysql (rw)
- **backup_sql**: serveur mysql (replica)
- **ox**: open-xchange 7
- **smtp**: serveur SMTP (postfix)
- **mx**: frontal MX
- **imap_front**: frontal IMAP (dovecot)
- **imap_store**: stockage IMAP (dovecot)
- **mail_filter**: filtrage des mails (antivirus, etc.)
- **solr**: moteur d'indexation de la recherche
- **backup_mail**: replica des mails (à placer sur une zone distante)
- **api_server**: serveur portant l'API de management
- **kube**: control-plane et worker
- **kube_worker**: worker à rattacher au control-plane
- **kubectl**: outils d'accès à kube
- **bastion**: machine permettant l'accès administrateur (ssh)
- **wireguard**: machine offrant une interface wireguard pour restreindre l'accès aux bastions

Ces rôles permettent de construire un inventaire distribuant les fonctionnalités sur les instances de la plateforme.
Une documentation complète de ces rôles et de leur utilisation est disponible dans [ROLES.md](../../../../ROLES.md)

Il en découle une architecture répartie sur les différentes machines de l'inventaire

### Architecture applicative 

### Architecture physique 

### Cloisonnement réseau, système et stockage 

### Interconnexions 

### Matrice de flux 

## Gestion des données du SI

### Chiffrement des données en transit et au repos 

### Journalisation 

## Accès au SI 

### Identification, authentification et gestion des droits d’accès 

### Accès à distance (nomadisme numérique, tiers) 

### Revue des comptes 

## Gestion du SI 

### Administration technique du système d’information 

### Déploiement et Intégration continue 

### Maintien en condition de sécurité 

### Veille, analyse et correction des vulnérabilités 

### Durcissement des composants du SI 

### Protection contre les codes malveillants 

### Supervision 

### Traitement des incidents

## Continuité d’activité




