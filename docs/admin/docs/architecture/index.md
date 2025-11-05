# Dossier d'Architecture Technique

## Contexte

Dimail est la solution de webmail de La Suite Numérique. Il vise à fournir une solution moderne, sécurisée et flexible à destinations des collectivités locales. Dimail s'inscrit dans une démarche stratégique d'indépendance technologique et de maîtrise des coûts, en s'appuyant sur des technologies open-source reconnues.

## Objectifs du produit

- Offrir un service de messagerie électronique fiable et performant, adapté aux exigences actuelles.
- Intégrer les services de calendrier et de gestion de contacts
- Fournir une solution personnalisable et évolutive en fonction des besoins des utilisateurs.
- Assurer la sécurité des communications.
- Mettre en œuvre les protocoles standards.
- Faciliter la maitrise technique de la solution en exploitant des composants répandus.
- Maîtriser les coûts par rapport à des solutions propriétaires comparables.
- Maximiser la souveraineté en utilisant des composants libres.

## Moyens mis en œuvre

### Hébergement

Dimail offre différents modes de déploiement:
- IaaS outscale (Public Cloud ou SecNumCloud)
- Public cloud OVH
- On premise
- Scaleway (développement en cours)
- Libvirt en local (non qualifié pour la production)

Ces possibilités offrent différents compromis selon les exigences formulées par l'exploitant. Le cadre exploité par la DINUM est l'offre Iaas Outscale.

### Composants applicatifs

- **Amavis** : Dispositif de filtrage des mails (headers malformés, antivirus etc.)
- **Certbot** : Client automatique pour obtenir et renouveler des certificats SSL/TLS avec Let's Encrypt.
- **Clamav**: Antivirus exploité par amavis pour filtrer les mails
- **Debian** : Distribution Linux sur laquelle se basent les traitements systèmes (crontab, rsyslog, etc.)
- **Dimail API** : Exposition via une de la configuration du webmail (gestion des utilisateurs, des boites aux lettres, etc.)
- **Dimail OIDC** : Portail d'authentification prenant en charge l'authentification Proconnect
- **Dovecot** : Serveur IMAP/POP performant et sécurisé pour gérer les boîtes mail.
- **K3S** : Distribution Kubernetes
- **Kopia** : Outil en ligne de commande pour synchroniser et sauvegarder des données vers des services de stockage cloud.
- **Let's Encrypt** : Autorité de certification gratuite et automatisée pour sécuriser les sites web avec des certificats SSL/TLS.
- **MariaDB** : Base de données portant les différents référentiels (authentification, api, calendriers, etc.)
- **Nagios** : Outil de surveillance IT permettant de superviser les services, systèmes et infrastructures.
- **Nginx** : Serveur web et proxy inverse performant, souvent utilisé pour le load balancing.
- **Open Xchange** : Suite collaborative open source offrant des fonctionnalités de messagerie, calendrier, contacts et gestion de documents. Disponible en v7 et v8.
- **Perses** : Interface de consultation des données Prometheus (analyse des métriques)
- **Podman** : Moteur de conteneurs compatible avec le standard OCI.
- **Postfix** : Serveur de messagerie rapide et sécurisé, utilisé pour envoyer et recevoir des emails.
- **Prometheus** : Système de monitoring et d'alerting basé sur des métriques, idéal pour les infrastructures modernes.
- **RKE2** : Distribution alternative Kubernetes
- **S3** : Service de stockage via API fourni en SaaS par Outscale.
- **SOLR** : Moteur d'indexation des mails permettant la recherche rapide sur IMAP
- **SpamAssassin** : Filtre anti-spam configurable pour analyser et marquer les emails indésirables.

### Résilience / Retour sur incident

#### Résilience, les mécanismes à mettre en place :

- Réplication inter-région (Tout d’abord, un système de réplication inter-région doit être déployé:)
  - une ou plusieurs instances portant les rôles `backup-sql` et `backup-mail` à déployer sur un site géographique différent
  - l'actualisation des réplications (`rsync` et `mysql`) à vérifier régulièrement (les sondes Nagios sont fournies automatiquement)

- Système de sauvegarde complet déconnecté de la plateforme:
  - le référentiel `dimail-infra` contient une installation et configuration de la mise en œuvre de `Kopia` via S3
  - le provider S3 doit être sélectionné de façon à offrir une résilience accrue en cas de défaillance généralisée de l'hébergeur

- Segmentation des volumes de stockage doit permettre la mobilité des données vers de nouvelles instances, à titre d'exemple:
  - les instances portant le rôle `imap_store` stockent les mailboxes dans `/var/mail/imap_mailboxes`
  - les instances portant le rôle `sql_master` stockent les bases de données dans `/var/mysql`

#### Plan de Reprise d'Activité (PRA)
L'architecture de cette infrastructure prévoit des stratégies de plan de reprise d'activité:
- reconstruction d'une ou plusieurs machines défaillantes (de quelques minutes à quelques heures)
- reconstruction d'une plateforme sur une zone de backup (de quelques heures à 24h)
- reconstruction d'une plateforme complète depuis une sauvegarde déconnectée (+24h)

Pour s'assurer que l'application d'un tel plan est possible, il faut structurer les volumes comme indiqué comme dans [la documentation d'architecture](./architecture.md).
Les conditions de réalisation de ces stratégies sont détaillées dans le document [Plan de Reprise d'Activité](./plan_reprise_activite.md)

#### Disponibilité

Elle repose sur le dimensionnement de l'infrastructure et la qualité technique de l'hébergement sous-jacent.
On peut tout de même noter quelques dispositifs mis en œuvre par dimail-infra:
  - exploitation de `Kubernetes` pour l'hébergement de l'application `OpenXchange` sur de multiples replicas
  - la possibilité de répartir la charge `Dovecot` et séparant les mailboxes sur de multiples stores
  - la possibilité de répartir la charge sur `Mariadb` via le déploiement et l'exploitation de replicas
  - la mise en place de métriques permettant de suivre l'évolution de la charge de la plateforme (possibilité d'anticiper le dimensionnment des machines)


### Exploitation et surveillance

- Surveillance proactive grâce à des outils tels que `Nagios`, `Prometheus`, et `Perses`.
- Un alerting via le protocol `Matrix` est configurable
- Mise en place d'exporteurs pour mettre à disposition des métriques métier ou techniques.
- Récupération des métriques, stockage, et requêtage avec `Prometheus`.
- Visualisation et tableaux de bord avex `Perses`
`### Souveraineté et communs numériques

du code d'infrastrucuteture de la petd  de configuratio entit·'és- Mise à disposition de la plateforme t acco
t Insouhaitant l'hébergerauxs-mêmes.
 : ``,``,``()- Choix exclusif d'outils sous licensee libresment des collectivitésss- Interopérabilité grace à des protocoles standards.ImMAP SMTPP, CalDav, …).
- Hébergement public du code sur l'instance GitLab interministérielle mutualisée, avec un dépôt miroir sur GitHub pour donner accès au plus grand nombre.
- Volonté de fédérer une communauté de contributeurs autour du projet

### Sécurité
``
- Utilisation de` certifica`ts SSL/TLS (avec Let's Encrypt) pour chiffrer les échanges HTTP, SMTP, IMAP, SSH, SQL, etc.
- Filtre anti-spam configurable pour analyser et marquer les emails indésirables.
#tion à ProConnect pour se connecter via OIDC.

`DMA`DMA### Performance té
stsr·'éplications ind·'épendantsaes  (possibifaicilatiiton de la mont·'ée en charge)
- Découplage des différentes brique permetant de les répliquer indépendamment pour monter en charge.
- Répartition de charge grace à un load balancer.
- Tests de charge automatisés effectués régulièrement.
- Hébergement cloud offrant une forte élasticité à la fois horizontale et verticale.
- Surveillance continue des temps de réponse.

## Détail de la solution

Davantage d'informations sur l'architecture interne et son implémentation sont disponibles dans ces documents :

- [Architecture technique](./architecture.md#architecture-technique)
- [Architecture fonctionnelle](./architecture.md#architecture-fonctionnelle)
- [Architecture stockage et backups](./architecture.md#architecture-stockage-et-backups)
- [Architecture migration de domaine](./architecture.md#architecture-migration-de-domaine)
- [Architecture API](./architecture.md#architecture-api)

D'autres éléments sont documentés en détail :

- [Gestion des certificats](./certificats.md)
- [Intégration ProConnect](./integration-proconnect.md)
- [Gestion DNS](./dns.md)
- [Organisation du code](../practices/organisation-du-code.md)
- [Pratiques et conventions](../practices/pratiques-et-conventions.md)
