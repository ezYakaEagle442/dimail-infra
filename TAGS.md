# Description des tags ansible

Le playbook ansible principal (`40_ansible/playbook.yml`) inclut de nombreux
rôles, et peut être (très) long à faire tourner en entier. C'est particulièrement
pénible pendant les phases de développement / mise au point / debug sur une
fonctionnalité particulière, ou quand on sait exactement quelle mise à jour
on veut déployer sur un environnement donné.

L'ensemble des rôles utilisés par le playbook principal est donc conçu pour
être piloté par des tags (parfois à différents niveaux) pour que seule une
partie du playbook puisse être jouée.

Voici les différents tags, présentés de manière hiérarchique. Quand un tag est
présenté hiérarchiquement sous un autre (par exemple, **check_env** et **check_vars**
sont sous **check**) c'est qu'il y a une implication de l'un à l'autre (ainsi,
si on lance le playbook sur le tag **check** les tâches portant les tags **check_env** et
**check_vars** seront jouées).

- **check**: vérifie que l'environnement semble conforme pour déployer
  une plateforme
  - **check_env**: vérifie l'environnement
  - **check_vars**: vérifie les variables Ansible déclarées dans l'inventaire
  - **check_sql**: vérifie la cohérence des rôles entre **sql_master** et **backup_sql**
    (on ne peut pas être le réplica d'un master qui n'existe pas, si un service utilise
    `master on slave` alors **slave** est bien un réplicat de **master**, etc).
- **vars**: (toujours joué, quel que soit le tag demandé) construit dynamiquement
  certaines variables (en cours de suppression pour migrer vers du calcul en
  python moins complexe à débugger)
- **cert**: fait tout le nécessaire pour construire / renouveler les certificats
  déployés par Ansible
  - **certvars**: calcule certaines variables utiles à la production des certificats
- **ssh_keys**: déploie les clefs SSH autorisées sur les machines
- **system**: déploie la configuration système de base
  - **disk**: assure que tous les filesystems sont formatés et montés
  - **logs**: met en place la configuration de `rsyslog`
  - **sticky_users**: quand une plateforme vierge est déployée en utilisant des volumes
    qui contiennent déjà des données, détecte et reprend les uid des utilisateurs clefs
    (`mysql`, `dovenull`, `api`, etc) pour assurer que les services seront déployés avec
    les bons uid, ce que Debian ne peut pas garantir seul.
  - **repo**: installe les différents dépôts Debian utilisés
  - **security**: installe quelques éléments de sécurité (`fail2ban`, configuration ssh, etc)
- **monitor**: installe et configure tout le nécessaire pour que `nagios` puisse superviser
  l'ensemble de la plateforme
  - **nagios**: installe et configure `nagios` sur le serveur de supervision
  - **prometheus**: installe et configure `prometheus`
  - **perses**: installe et configure `perses` pour avoir des graphiques à partir des données
    de `prometheus`
  - **monitorhost**: ajoute chacune des machines dans la configuration de `nagios` pour la
    partie commune de la supervision (ping, SSH, etc)
  - **monitorcert**: ajoute la supervision des certificats (date de validité) sur les protocoles
    où le certificat en question est utilisé (SMTP, IMAP, HTTP, etc)
  - **monitordb**: ajoute la supervision des serveurs de bases de données
  - **monitorox**: ajoute la supervision des serveurs `open-xchange`
  - **monitorsmtp**: ajoute la supervision des serveurs `postfix`
  - **monitorimap**: ajoute la supervision des serveurs `dovecot`
  - **monitorldap**: ajoute la supervision des serveurs `openldap` (deprecated)
- **api**: installe et configure le serveur d'API qui permet de piloter la plateforme
  - **apidb**: mise en place des bases de données du serveur d'API
  - **apivars**: calcule des variables nécessaires à la configuration du serveur d'API
  - **apislave**: installation sur les machines des scripts dont le serveur d'API aura
    besoin pour les piloter
  - **apiadmin**: création du premier admin dans l'API, pour assurer sa sécurisation
- Services de messageries:
  - **ox**: installe et configure le webmail `open-xchange`
    - **oxinit**: installation de base d'OX (packages, setup initial, création des bases centrales)
    - **oxfront**: installe la partie front (sur la machine ayant le rôle **webfront**)
    - **oxplugins**: installe et configure les plugins écrits par la DINUM
    - **oxdb**: configuration des bases de données de service pour OX
    - **oxconfig**: mise à jour des fichiers de configuration d'OX
    - **oxadminscripts**: installe les scripts d'administration d'open-xchange (deprecated,
      remplacé par l'API)
  - **ox8**: déploie les applications openXchange 8 en fonction des `kube_apps` qui la réclament (voir `kubectl` dans ROLES.md)
  - **amavis**: (deprecated, remplacé par le tag **spam**) installe et configure `amavis` (filtrage anti-virus et anti-spam)
  - **spam**: installe et configure les outils de filtrage de mail (`amavis` et `spamassassin`)
    sur les machines chargées du filtrage du mail
  - **smtp**: installe et configure la partie transport de la messagerie (`postfix`)
    - **smtpdb**: mise en place des bases de données utilisées par `postfix`
  - **imap**: installe et configure `dovecot`
    - **imapdb**: mise en place des bases de données utilisées par `dovecot`
    - **imap_master**: installe la partie spécifique aux serveurs IMAP principaux
- **webfront**: installe et configure le frontal web de l'ensemble des services
- **mariadb**: installe et configure le serveur `mariadb` (pour sa partie commune)
  - **replica**: active la réplication entre le serveur master et le serveur slave pour
    la base de données
- **keycloak**: installe et configure `keycloak` (uniquement utilisé pour certains tests)
  - **keycloak_config**: configure `keycloak`
- **kube**: Installe les clusters kubernetes (`kube` + `kube_worker` + `kubectl`)
- **kube_controlplane**: Installe les serveurs `kube`
- **kube_worker**: Installe les workers (échoue si les kubes correspondant ne sont pas installés)
- **kubectl**: Installe les environnements kubectl sur les machines correspondantes (échoue si les kubes ne sont pas installés)
- **test_data**: (pas joué par défaut) crée des comptes de test sur la plateforme, en fonction
  des données présentes dans les variables Ansible
- **ldap**: (deprecated) installe et configure un serveur LDAP
  - **ldapssl**: (deprecated) configure le chiffrement des connexions au serveur LDAP
- **services**: (toujours joué, quel que soit le tag demandé) assure que les
  services sont dans l'état voulu (par exemple à l'arrêt quand on les a
  explicitement arrêtés alors qu'un autre job du playbook a pu les redémarrer)
- **cyberwatch**: install les outils de CyberWatch (???)
  - **run_cyberwatch**: ???
- **reboot**: (pas joué par défaut) reboot l'ensemble des machines. Doit être exécuté seul, et 2 fois de suite (parce que reboot des bastions).
- **destroy_nginx**: (pas joué par défaut) suppression des configurations d'nginx, doit être exécuté seul et être suivi d'une exécution totale du playbook pour reconstituer les configurations.
- **force_upgrade**: (pas joué par défaut) doit être exécuté seul, applique tous les upgrades proposés par apt sur toutes les machines.

