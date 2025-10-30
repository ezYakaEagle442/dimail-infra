# Architecture

## Architecture technique
Le système de déploiement permet d'attribure des rôles aux différentes instances. Voici un aperçu de ces roles:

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

Ces rôles permettent de construire un inventaire distribuant les fonctionnalités sur les instances de la plateforme.

## Matrice de flux
Les flux réseaux sont dérivés de la répartition des roles dans l'inventaire des machines.
Par exemple, pour cette répartition de roles:

| serveur | roles |
| :--------------- |:-------------|
| backup  | bastion, backup_mail, backup_sql, cert_user                           |  
| kube    | kube, bastion                                                         |  
| main    | api_server, cert_manager, bastion, sql_master, ox, webfront,          |  
|         | mail_filter, imap_store, smtp, mx, imap_front                         |  
| monitor | monitor, bastion, cert_user, kubectl                                  |  
| worker  | kube_worker, bastion                                                  |  

Les flux autorisés sur la plateforme seront:
```mermaid
flowchart LR
  backup --22/tcp--> kube
  backup --22/tcp--> main
  backup --22/tcp--> monitor
  backup --22/tcp--> worker
  backup --3306/tcp--> main
  backup --873/tcp--> main
  internet --110/tcp--> main
  internet --143/tcp--> main
  internet --22/tcp--> backup
  internet --22/tcp--> kube
  internet --22/tcp--> main
  internet --22/tcp--> monitor
  internet --22/tcp--> worker
  internet --25/tcp--> main
  internet --4190/tcp--> main
  internet --443/tcp--> backup
  internet --443/tcp--> main
  internet --443/tcp--> monitor
  internet --465/tcp--> main
  internet --587/tcp--> main
  internet --80/tcp--> backup
  internet --80/tcp--> main
  internet --80/tcp--> monitor
  internet --993/tcp--> main
  internet --995/tcp--> main
  kube --10250/tcp--> worker
  kube --22/tcp--> backup
  kube --22/tcp--> main
  kube --22/tcp--> monitor
  kube --22/tcp--> worker
  kube --2379-2380/tcp--> worker
  kube --5001/tcp--> worker
  kube --51820-51821/udp--> worker
  kube --6443/tcp--> worker
  kube --8472/udp--> worker
  main --22/tcp--> backup
  main --22/tcp--> kube
  main --22/tcp--> monitor
  main --22/tcp--> worker
  main --3306-3326/tcp--> backup
  monitor --0/icmp--> backup
  monitor --0/icmp--> kube
  monitor --0/icmp--> main
  monitor --0/icmp--> worker
  monitor --10250/tcp--> kube
  monitor --10250/tcp--> worker
  monitor --22/tcp--> backup
  monitor --22/tcp--> kube
  monitor --22/tcp--> main
  monitor --22/tcp--> worker
  monitor --3306-3326/tcp--> backup
  monitor --3306/tcp--> main
  monitor --5666/tcp--> backup
  monitor --5666/tcp--> kube
  monitor --5666/tcp--> main
  monitor --5666/tcp--> worker
  monitor --6443/tcp--> kube
  monitor --8000/tcp--> main
  monitor --873/tcp--> main
  monitor --9080/tcp--> backup
  monitor --9080/tcp--> main
  monitor --9100/tcp--> backup
  monitor --9100/tcp--> kube
  monitor --9100/tcp--> main
  monitor --9100/tcp--> worker
  monitor --9154/tcp--> main
  monitor --9306-9326/tcp--> backup
  monitor --9306/tcp--> main
  monitor --9900/tcp--> main
  worker --10250/tcp--> kube
  worker --22/tcp--> backup
  worker --22/tcp--> kube
  worker --22/tcp--> main
  worker --22/tcp--> monitor
  worker --2379-2380/tcp--> kube
  worker --5001/tcp--> kube
  worker --51820-51821/udp--> kube
  worker --6443/tcp--> kube
  worker --8472/udp--> kube
```
## Architecture fonctionnelle

Vue par composants et flux fonctionnels.

![Schéma d'architecture fonctionnelle](../../static/img/architecture-fonctionnelle.excalidraw.png)

## Architecture stockage et backups

Description des données stockées et de la gestion des sauvegardes.  
Les services sans état ne sont pas représentés.  
Les états de service non sauvegardés peuvent être reconstruits.  

| Composant                      | Stockage           | Données                                                         | Backup                                      |
| ------------------------------ | ------------------ | --------------------------------------------------------------- | --------------------------------------------|
| Webmail backend (Open-Xchange) | MySQL (2 réplicas) | Comptes locaux, autres service (agenda, carnet d'adresse, …), … | `mysqldump` et `kopia` (1/j)                |
| API                            | MySQL (2 réplicas) | Domaines                                                        | `mysqldump` et `kopia` (1/j)                |
| cert-manager                   | Filesystem         | certificats, fragments de conf NGINX, postfix, dovecot          | réplication en zone backup (role cert_user) |
| Messagerie (OIDC)              | MySQL (2 replicas) | Sessions ProConnect                                             | `mysqldump` et `kopia` (1/j)                |
| Mail server (Postfix)          | Filesystem         | Spools, queues                                                  | aucun, données très périssables             |
| Mail server (Postfix)          | MySQL (2 réplicas) | alias, relay                                                    | `mysqldump` et `kopia` (1/j)                |
| IMAP server (Dovecot)          | Filesystem         | emails, dossiers, …                                             | `rsync` 1/h et `kopia` (1/j)                |
| IMAP server (Dovecot)          | MySQL (2 réplicas) | comptes                                                         | `mysqldump` et `kopia` (1/j)                |
| Indexation Solr (Dovecot)      | Filesystem         | indexations du contenu des mails (full-text)                    | aucun, données très périssabes              |

### Segmentation des volumes à prévoir
Les rôles attribués aux instances ont un impact immédiat sur les emplacements de stockage des données. 
Les deux tableaux ci-dessous doivent vous permettre de 
#### Volumes de la région principale

| role de l'instance    | chemin                             | données                    | impact                                 | donnée reconstructible |
|-----------------------|------------------------------------|----------------------------|----------------------------------------|------------------------|
| smtp, mx              | /var/spool/postfix                 | queues postfix             | isolation (performance, saturation)    | inutile                |
| cert_manager          | /opt/certs                         | certificats ssl            | persistence                            | oui                    |
| sql_master            | /var/mysql                         | bases de données           | isolation + persistence                | non                    |
| imap_store            | /var/mail                          | contenu des mailboxes      | isolation + persistence                | non                    |
| solr                  | /var/solr                          | indexation de la recherche | isolation                              | oui                    |
| imap_store imap_front | /var/log/mail                      | journaux d'activité imap   | isolatio                               | inutile                |
| smtp mx mail_filter   | /var/log/mail                      | journaux d'activité smtp   | conservation des logs                  | inutile                |
| webfront              | /var/log                           | journaux du reverse proxy  | conservation des logs                  | inutile                |

#### Volumes de la région backup


| role de l'instance    | chemin                             | données                    | 
|-----------------------|------------------------------------|----------------------------|
| backup_sql            | /backup/mysql/<instance répliquée> | réplica mysql              |
| backup_mail           | /backup/mail/<instance répliquée>  | mailboxes                  |

## Plan de Reprise d'Activité (PRA)

L'architecture de cette infrastructure prévoit des stratégies de plan de reprise d'activité:
- reconstruction d'une ou plusieurs machines défaillantes (de quelques minutes à quelques heures)
- reconstruction d'une plateforme sur une zone de backup (de quelques heures à 24h)
- reconstruction d'une plateforme complète depuis une sauvegarde déconnectée (+24h)

Les conditions de réalisation de ces stratégies sont détaillées dans le document [Plan de Reprise d'Activité](./plan_reprise_activite.md)


## Architecture migration de domaine

![Schéma d'architecture de migration de domaine](../../static/img/architecture-migration-domaine.excalidraw.png)

1. Accès aux mails d'un domaine en cours de migration;
2. Récupération des informations du compte (`username`, `domaine`, `password`, `imap_proxy`, etc.) ainsi que du status de migration. Se base sur ces information pour décider où récupérer les emails;
3. Si le compte n'est pas local, connexion au Dovecot autoritaire avec des identifiants admin et le nom du compte en question (username: `<compte>*master`, password: `<master_password>`).

## Architecture API

L'API Dimail centralise la gestion de la configuration de la plateforme et permet d’exécuter diverses actions (création, modification ou suppression de boîtes aux lettres, utilisateurs, groupes, domaines, etc.) via des appels HTTP, sans nécessiter de modifications du code Ansible.

L’utilisation d’appels HTTP facilite l’intégration avec d'autres outils ou scripts, permettant d'automatiser les tâches d'administration courantes. Par ailleurs, les journaux d'activité assurent la traçabilité des actions réalisées.

La spécification OpenAPI est disponible [ici](https://api.ox.numerique.gouv.fr/docs).

Responsabilité et flux fonctionnels de l'API:

![Schéma d'architecture API](../../static/img/architecture-api.excalidraw.png)
