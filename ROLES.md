## Sur les serveurs sql

Les variables **smtp_sql**, **imap_sql**, **api_sql** et **ox_sql** permettent de dire
sur quel serveur sql doivent se connecter les services concernés.

Syntaxes possibles:
- **master**: La machine **master** doit avoir le rôle **sql_master**, le service s'y
  connectera pour ses écritures et pour ses lectures
- **master on slave**: La machine **master** doit avoir le rôle **sql_master**, la machine
  **slave** doit avoir le rôle **backup_sql** et doit lister **master** dans les machines
  qu'elle réplique. Le service se connectera sur le conteneur slave pour ses lectures et
  sur le serveur master pour ses écritures (quand ça a du sens).

## Rôles des machines (groupes dans l'inventaire)

- **mecol**: regroupe toutes les machines
- **monitor**: groupe obligatoire, contient une seule machine, qui fait la supervision
- **cert_manager**: la machine qui produit les certificats
- **cert_user**: les machines qui utilisent les certificats
- **webfront**: les machines qui font le frontal web, s'il y en a plusieurs (pas bien
  géré pour le moment) elles sont en load-balancing
- **sql_master**: un serveur sql, variables obligatoires:
  - **sql_server_id**: d'habitude, pour un master, c'est 1
- **backup_sql**: un serveur qui fera tourner des slaves sql dans des conteneurs, variables
  obligatoires:
  - **backup_sql_src**: liste des masters à répliquer ['machin:4', 'truc:8'] lancera deux
    conteneurs, l'un pour répliquer les bases du serveur 'machin', le slave aura le sql_server_id 4,
    l'autre pour répliquer les bases du serveur 'truc'. Les deux machines machin et truc doivent
    être à l'inventaire, et doivent avoir le rôle **sql_master**
- **ox**: un serveur open-xchange, variables obligatoires:
  - **ox_sql**: les serveurs sql à utiliser pour OX
  - **ox_name**: le nom du serveur openxchange (la ligne de la table **server** dans la base
    **configdb**)
  - **ox_store**: le mode de gestion du filestore, soit **file**, soit **s3**
  - **ox_params**: liste de
    - **imap** pour dire que l'authent se fait en imap, ou (exclusivement)
    - **oidc** pour dire que l'authent se fait en OIDC,
    - **prov** pour dire que c'est sur cette machine que l'API va appeler les commandes de
      manipulation des comptes OX
- **smtp**: le serveur frontal SMTP, qui répond à smtp.domaine.client.com (gère l'envoie de mail
  par des users authentifiés), il peut y en avoir plusieurs (en load balancing), il doit avoir
  les certificats, variables obligatoires:
  - **smtp_sql**: serveurs sql à utiliser pour postfix
- **mx**: le serveur frontal MX, variables obligatoires:
  - **smtp_sql**: serveurs sql à utiliser pour postfix
- **imap_front**: le serveur IMAP frontal (qui prend les connexions des utilisateurs), variables
  obligatoires:
  - **imap_sql**: serverus sql à utiliser pour dovecot
- **imap_store**: les serveurs qui vont stocker les mails
- **mail_filter**: les serveurs qui font le filtrage de contenu (amavis), s'il y en a plusieurs
  ce sera en load balancing, doit répondre au nom spam.domain.technique.fr
- **solr**: ce serveur fera de l'indexation des mails, pas clair qu'il puisse y en avoir
  plusieurs...
- **backup_mail**: ce serveur fera une copie des mails d'un ou plusieurs **imap_store** en rsync,
  variables obligatoires:
  - **backup_mail_src**: liste des machines (au sens de l'inventaire), qui ont le rôle **imap_store**,
  et dont on copie les mails en rsync
- **api_server**: c'est sur cette machine que tournera le conteneur avec l'API, le domaine
  api.domaine.technique.fr doit pointer ici
- **kube**: un serveur kubernetes sera installé sur cette machine. variables obligatoires:
  - **kube_flavor**: `rke2` ou `k3s`
- **kube_worker**: un noeud kubernetes sera installé sur cette machine. Variables obligatoires:
  - **control_plane**: doit contenir le nom du serveur à rejoindre
- **kubectl**: les outils d'administration de kubernetes seront installés sur cette machine. Variables obligatoires:
  - **kubes**: doit contenir la liste des serveurs à gérer

Règles de gestion identifiées:
- une machine peut avoir presque tous les rôles, sauf cas aberrants, ainsi...
- **imap_store** et **backup_mail** doivent être sur des machines différentes
- **sql_master** et **backup_sql** doivent être sur des machines différentes
- **smtp** et **mx** sont probablement séparables en machines distinctes, mais on n'a pas testé
- une machine **ox** peut aussi être **backup_sql**, et se connecter à elle-même pour
  les lectures SQL, c'est une nette amélioration des performances (surtout si le master est
  un peu loin sur le réseau), mais toutes les machines
  utilisant la même configuration vont utiliser le même slave en lecture...
- **kube** et **kube_worker** doivent être sur des machines différentes

Dans la configuration la plus simple, il y a une seule machine, donc pas de backup
externe, et pas de supervision (elle pourrait peut-être prendre le rôle **monitor**
mais on n'a pas trop testé et ça n'a pas beaucoup de sens), elle prend les rôles:
- **cert_manager**
- **webfront**
- **sql_master**
- **ox**
- **kube** et **kubectl**
- **imap_front**
- **imap_store**
- **smtp**
- **mx**
- (**mail_filter**, optionnel)
- (**solr**, optionnel)
- (**api_server**, optionnel)

Le trajet d'un mail entrant est le suivant (un peu aberrant pour le moment):
- **mx**: reçoit le mail, fait filtrer (antispam, avec spamc) par...
- **mail_filter**: fait tourner spamassassin sur le mail,
- **mx** reprend la main (à la fin de spamc, réinjecte le mail par un appel à sendmail),
  forward le mail vers amavis sur...
- **mail_filter**: fait tourner amavis, fait suivre le mail vers...
- **smtp**: prend le résultat d'amavis, lookup du user pour délivrer en LMTP vers...
- **imap_store**: reçoit le mail en LMTP et le stock dans la boîte, le fait
  indexer par...
- **solr**: fait l'indexation du nouveau mail

## Rôles ansible (pas à jour)

### ox8
Installation d'OpenXchange 8.
Ce rôle nécessite l'installation d'un cluster kube interne à la plateforme.

#### variables nécessaires
##### machine webfront
- `ox8_clusters`: liste des clusters ox8 disponibles
- `ox8_cidrs`: map des clusters vers la liste des cidrs de clusters externes (ici, vide)

##### machine kubectl
- `kube_apps`: liste des clusters ox8 (i.e. `app_name` ) à installer dans kubernetes
- `{{ app_name }}_app`: doit être égal à 'ox8', testé par le rôle ox8 pour savoir qu'il doit installer ox8 et pas autre chose. 
- `{{ app_name }}_kube`: cible le cluster kube sur lequel doit être installé l'app par son nom. Ce cluster doit présent dans la variable `kubes`.

### cert_http

#### Description

Ce rôle manipule les configurations du proxy http (Nginx en règle général) afin que les challenges HTTP Let's Encrypt puissent fonctionner avec des sous-domaines qui pointent sur les machines cibles, en coordination avec le cert_manager.

#### Dépendance

Ce rôle fait appel au rôle :
  * `nginx_server`

### cert_manager

#### Description

Ce rôle permet de centraliser les certificats dans un serveur et d'ouvrir une configuration `rsync` en mode serveur pour que ces derniers se synchronisent dans les machines clientes. 

#### Dépendance

Ce rôle fait appel au rôle :
* `rsync_server`

### cert_user

#### Description

Ce rôle permet de configurer un cron qui récupère régulièrement les certificats produits par `cert_manager`.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### db_server

#### Description

Ce rôle permet de créer et de configurer le serveur de bases de données MariaDB sur la cible (primary + replica).

#### Dépendance

Ce rôle fait appel au rôle :
* `rclone_access`

### icinga

#### Description

Ce rôle permet l'installation et la configuration de l'outil `icinga` afin de superviser le système.
#### Dépendance

Ce rôle fait appel au rôle :
* `nginx_server`

### imap_master

#### Description

Ce rôle permet de centraliser les configurations `imap` dans un serveur et d'ouvrir une configuration `rsync` en mode serveur pour que ces derniers se synchronisent dans les machines clientes.


#### Dépendance

Ce rôle fait appel au rôle :
* `rsync_server`

### imap_server

#### Description

Ce rôle permet l'installation et la configuration de dovecot.

#### Dépendance

Ce rôle fait appel au rôle :
* `nginx_server`
* `rclone_access`

### imap_slave

#### Description

Ce rôle permet de configurer la réplication par rsync+cron des données des mails sur le serveur de backup. 

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### nginx_server

#### Description

Ce rôle installe et configure `nginx` proxy http.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### ox_server

#### Description

Ce rôle permet l'installation et la configuration d'OpenXchange.

#### Dépendance

Ce rôle fait appel au rôle :
* `nginx_server`

### prometheus

#### Description

Ce rôle installe et configure `Prometheus` pour monitorer le système. 
  * Si le serveur a un rôle de monitoring, il installera la partie serveur
  * Sinon, il installera les exporters.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### rclone_access

#### Description

Ce rôle installe et configure `rclone` pour avoir accès au bucket S3.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### rsync_server

#### Description

Ce rôle installe `rsync` et configure ce dernier en attente d'autres configurations.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### secure_vms

#### Description

Ce rôle renforce la sécurité des serveurs avec différents réglages, sur le système et OpenSSH notamment.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### setup_disk

#### Description

Ce rôle s'assure que les volumes (raw disk) sont montés sur les bons chemins.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### setup_logs

#### Description

Ce rôle configure les dossiers de `logs` des systèmes.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### setup_repo

#### Description

Ce rôle configure les repositories Debian nécessaires aux installations de dépendances.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### setup_systeme

#### Description

Ce rôle permet d'installer et de configurer les logiciels requis pour le bon fonctionnement du système.

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.

### smtp_server

#### Description

Ce rôle installe et configure postfix.

#### Dépendance

Ce rôle fait appel au rôle :
* `nginx_server`

### test_data

#### Description

Ce rôle teste les données présentes sur le serveur. 

#### Dépendance

Ce rôle fait appel à aucun autre rôle ni collection.


