# Rôles
Les rôles permettent de distribuer les fonctionnalités sur la plateforme.
Ils impactent automatiquement:
- les autorisations de flux réseau (selon l'hébergement choisi)
- l'installation et la configuration des modules logiciels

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
      manipulation des comptes OX (une seule machine doit porter cette information)
- **smtp**: le serveur frontal SMTP, qui répond à smtp.domaine.client.com (gère l'envoie de mail
  par des users authentifiés), il peut y en avoir plusieurs (en load balancing), il doit avoir
  les certificats, variables obligatoires:
  - **smtp_sql**: serveurs sql à utiliser pour postfix
- **mx**: le serveur frontal MX, variables obligatoires:
  - **smtp_sql**: serveurs sql à utiliser pour postfix
- **imap_front**: le serveur IMAP frontal (qui prend les connexions des utilisateurs), variables
  obligatoires:
  - **imap_sql**: serveur sql à utiliser pour dovecot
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
- En cas de déploiement d'une plateforme avec openXchange8, le rôle **ox** reste obligatoire sur 
  au moins une machine et **ox_param** doit contenir `prov` pour permettre à l'API de fonctionner.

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

## Configuration des connections sql

Les variables **smtp_sql**, **imap_sql**, **api_sql** et **ox_sql** permettent de déclarer
sur quel serveur sql doivent se connecter les services concernés.

Valueurs possibles:
- **nom_du_master**: La machine **nom_du_master** doit avoir le rôle **sql_master**, le service s'y
  connectera pour ses écritures et pour ses lectures
- **master on slave**: La machine **master** doit avoir le rôle **sql_master**, la machine
  **slave** doit avoir le rôle **backup_sql** et doit lister **master** dans les machines
  qu'elle réplique. Le service se connectera sur le conteneur slave pour ses lectures et
  sur le serveur master pour ses écritures (quand ça a du sens).

## Déroulement du playbook et rôles ansible
### Vérification de l'environnement 
- `set_ox8_facts`: popule les variables `ox8_clusters` à partir des inventaires OVH (openstack)
- `check_env`: vérifie que l'environnement dispose bien des composants nécessaires
- `check_attrs`: vérifie l'intégrité des variables inter-dépendantes (i.e. `kube_apps` et `fooapp_kube`)
- `check_var`: vérifier que les variables correspondent bien au type attendu (json schema)

Ces rôles doivent permettre d'anticiper les erreurs d'exécution liées à une mauvaise configuration des variables.

### Installation du système de base
- `setup_disk`: s'occupe du montage des volumes mis à disposition dans l'inventaire (outscale et ovh).
- `setup_logs`: configuration de rsyslog (rotation et répartion des journaux)
- `sticky_users`: détecte les UID des comptes de service en cas d'installation sur des volumes déjà garnis (mysql/dovecot)
- `setup_repo`: installe le repositories debian
- `setup_system`: configure l'environnement (bashrc, vimrc, stratégie d'upgrade etc.)
- `setup_security`: traite les paramètres de sécurité (root login ssh etc.)

### Installation de la supervision
- `nagios_base`: Installation du backend nagios
- `nagios_web`: Installation du frontend nagios
- `prometheus`: Installation d'un serveur prometheus
- `perses`: Installation d'un conteneur perses

### Mise en place du monitoring de base
- `monitor_host`: Installe un serveur NRPE sur tous les serveurs et ajoute leur supervision côté Nagios.

### Installation des serveurs http
Cette installation a lieu sur toutes les machines pour permettre la génération des certificats SSL.
- `cert_http`: Installation de la configuration nginx pour certbot
- `cert_manager`: Mise en place de certbot sur la machine du groupe `cert_manager`
- `cert_user`: Mise en place de la réplication des certificats sur les machines du groupe `cert_user`
L'installation des serveurs nginx est traitée en dépendance par le rôle `nginx_server`

### Installation Webfront
- `webfront`: Installe le reverse proxy
- `ox_static`: Dépendance qui installe les parties statiques d'`ox_server` sur la machine webfront
Ce rôle effectue des actions sur le groupe webfront et sur le monitoring:
- mise en place de la configuration de reverse proxy pour les différentes applications (webmails, api)
- mise en place du monitoring Nagios des composants gérés par webfront

#### Variables spécifiques
- `dimail_login_package_url`: url d'un package debian déployant une page de login dans `$http_root/customLogin`
- `default_webmail`: désigne le webmail par défaut associé aux domaines qui ne portent pas l'information de webmail par défaut.
  - `ox-7` permet de pointer sur le cluster ox-7 installé par le rôle `ox_server`
  - il est également possible de mettre l'identifiant d'une `kube_app`. L'administrateur avisé fera en sorte qu'il s'agisse bien d'une application intéressante :)

### Installation MariaDB (prod + backup)
- `db_server`: Mise en place des serveurs mariadb
- `backup_sql`: Installation et initialisation des serveurs de réplication dans des conteneurs
- `db_user`: Autorisation de se connecter à tous les serveurs mysql pour le groupe OX

### Installation de Keycloak (WIP: non fonctionnel)
- `keycloak`: Installe keycloak dans un conteneur et prend en charge la configuration avec pro-connect

### Installation openXchange 7
- `ox_server`: prend en change l'installation des composants et la mise en route d'une instance openXchange 7 
#### Variables essentielles
- `ox_admin_username`
- `ox_admin_password`
- `ox_username`
- `ox_password`

#### Configuration pour Open-ID
**TODO**

### Installation Kubernetes
- `kube_server`: prend en charge l'installe des noeuds et des control planes et du tooling (helm/kubectl)
#### Variables essentielles
##### Groupe `kube` (1 machine maximum)
- `kube_flavor`: peut valoir `k3s` ou `rke2`. Un changement nécessite la destruction manuelle du cluster
##### Groupe `kube_worker`
- `control_plane`: prend le nom de la machine du groupe `kube`
##### Groupe `kubectl`
- `kubes`: liste des control-planes à configurer sur les machines du groupe `kubectl`.
- `kube_apps`: liste des applications à déployer sur les clusters (par exemple `['myapp']`).
- `myapp_kube`: désigne le control-plane du cluster sur lequel déployer l'application `myapp`.
- `myapp_app`: code de l'application à installer ('ox8' pour openXchange 8) pour l'application `myapp`

Pour chaque valeur de `kube_apps`, il doit exister le couple `foo_kube`, `foo_app` correspondant.

### Installation des applications kubernetes (e.g. openXchange 8)
- `ox8`: Prépare et applique les templates des charts kubernetes

Ce rôle nécessite un cluster kube interne à la plateforme (voir Kubernetes) et la configuration d'une `kube_app` dans les variables du groupe kubectl.
Les charts sont laissés en place sur la machine `kubectl` sur laquelle est configurée la `kube_app` (`myapp` pour l'exemple) dans le profil utilisateur `kube_{{ myapp_kube` }}}

### Installation de l'infrastructure de messagerie
- `smtp_server`: Installation de postfix
- `mail_filter`: installation des composants anti-spam/anti-virus
- `setup_solr`: Installation du moteur d'indexation des mails
- `imap_server`: Installation de dovecot
- `backup_mail`: Installation des réplications vers les serveurs backup

### Mise en place de l'API
- `api_server`: Installation du conteneur `dimail-api`
- `api_slave`: Installation des composants de contrôle sur les serveurs le nécessitant et création de l'utilisateur `api` pour permettre l'accès par ssh
- `api_admin`: Enregistrement/vérification de la présence du premier utilisateur admin de l'API.

### Installation de l'API
#### Roles
- `api_server`: Installation de l'API dans un conteneur podman sur les serveur portant le rôle `api_server`
- `api_admin`: Création du premier utilisateur (admin) de l'API
(i.e. `kube_apps` et `fooapp_kube`)- `api_slave`: Installation des scripts nécessaires à l'API sur les machines portant le rôle `api_slave`

#### Variables
- `api_password`: les identifiants de l'utilisateur admin initialisé pendant l'installation
```
api_password:
  foo_env:
    user: myadminusername
    password: myadminpassword
```
- `api_jwt_secret`: un secret pour chiffrer les tokens (sensible)
- `api_server_container_tag`: le tag désignant la version à installer (voir gitlab.mim-libre.fr/dimail/dimail-api)

### Installation d'OpenXchange 8.
#### Roles
- `ox8`: Prépare et applique les templates des chats kubernetes
Ce rôle nécessite un cluster kube interne à la plateforme (voir Kubernetes) et la configuration d'une `kube_app` dans les variables du groupe kubectl.
Ce rôle est également dépendant de la publication d'openXchange sur `webfront`.
#### Variables notables
##### Groupe webfront
- `kube_apps`: cette variable doit contenir au moins une application de type ox8 pour que le rôle fasse quelque chose
ci-dessous un exemple commenté tiré de l'installation `30_libvirt`
```yaml
kube_apps:
  virtox8: 
    access: internal # or external if upstream is not a kube known to ansible, i.e. a real internet hostname
    source_cidrs: [] # e.g. ['1.2.3.4/32'], will whitelist these ips in fail2ban
    kube: "{{ groups['kube'].0 }}" # a `kube` name or "anyhost.example.com" if it's the cluster where your app is deployed
    services: ["webfront:8888"] # would be transmitted by terraform/tags, no effect in ansible at the moment
    targets: ["main:3306"] # would be transmitted by terraform/tags, no effect in ansible at the moment
    app: ox8 # ox8 means it will be handled by the 'ox8' role. Any other value requires to create a specific role to handle it
    domain_prefix: ox8 # will use hostnames for kube_apps like <kube_app_name>.<domain_prefix>.<tech_domain.name>
```

##### Groupe `kubectl`
- `kube_apps`: liste des clusters ox8 (i.e. `app_name` ) à installer dans kubernetes
- `{{ app_name }}_app`: type de l'application à installer (`ox8` correspond à openXchange 8). 
- `{{ app_name }}_kube`: cible le cluster kube sur lequel doit être installé l'app par son nom. Ce cluster doit présent dans la variable `kubes`.

### Installation Kubernetes
#### Rôles
- `kube`: se charge de l'installation de `k3s` ou `rke2` (voir `kube_flavor`)
Pour le moment, cette installation ne prend en charge qu'un seul control plane par cluster qui porte les fonctions kube API.

#### Variables notables
##### Groupe `kube` (1 machine maximum)
- `kube_flavor`: peut valoir `k3s` ou `rke2`. Un changement nécessite la destruction manuelle du cluster
##### Groupe `kube_worker`
- `control_plane`: prend le nom de la machine du groupe `kube`
##### Groupe `kubectl`
- `kubes`: liste des control-planes à configurer sur les machines du groupe `kubectl`.
- `kube_apps`: liste des applications à déployer sur les clusters (par exemple `['myapp']`).
- `myapp_kube`: désigne le control-plane du cluster sur lequel déployer l'application `myapp`.
- `myapp_app`: code de l'application à installer ('ox8' pour openXchange 8) pour l'application `myapp`

Pour chaque valeur de `kube_apps`, il doit exister le couple `foo_kube`, `foo_app` correspondant.

### Installation Webfront
Prend en charge l'installation du reverse proxy de la plateforme
#### Roles
- `webfront`: Installe le reverse proxy
- `set_ox8_facts`: Calcule les variables nécessaires à partir d'un inventaire OVH

#### Variables notables
- `dimail_login_package_url`: url d'un package debian déployant une page de login dans `$http_root/customLogin`
- `default_webmail`: désigne le webmail par défaut associé aux domaines qui ne portent pas l'information de webmail par défaut.
  - `ox-7` permet de pointer sur le cluster ox-7 installé par le rôle `ox_server`
  - il est également possible de mettre l'identifiant d'une `kube_app`. L'administrateur avisé fera en sorte qu'il s'agisse bien d'une application intéressante :)

### Creation des contextes de test et d'utilisateurs (obsolète)
- `test_data` est le rôle qui se charge de l'initialisation de contextes et d'utilisateurs.
Ce rôle devient obsolète et l'usage de l'API pour provisionner ces éléments est conseillé.

### Install LDAP server (obsolète)
- `ldap_server`: installe openldap et initialise des choses dedans… 
L'état du développement de la gestion LDAP est arrêté, il est conseillé de ne pas utiliser ce rôle en l'état.

### Vérification de l'état des services
- `services_status`: met les services postfix/dovecot/OX dans l'état décrit dans la variable `services_state`: vaut `started` ou `stopped`
Cette variable est prise en compte à chaque étape interagissant avec l'état des services pour les laisser dans l'état souhaité.
 
### Déploiement Ohlala-croissant
- `setup_ohlala_api`: rôle spécifique à la DINUM

### Install Cyberwatch scripts
- `cyberwatch`: le rôle installe et planifie les scripts propres aux relevés de sécurité Cyberwatch. L'utilisation de ce rôle n'a pas de sens si vous ne disposez pas d'une license cyberwatch. 

### Redémarrage global des VMs
- `reboot_vm`: ce rôle n'est exécuté que lorsque le tag `reboot` est précisé dans la commande.
**au cas où ce n'est pas suffisamment évident, ce rôle provoque une interruption globale du service**
