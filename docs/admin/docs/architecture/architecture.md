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
La 

![Schéma d'architecture technique](../../static/img/architecture-technique.excalidraw.png)

```mermaid
flowchart LR
   backup01 --3306/tcp--> mail01
  backup01 --873/tcp--> mail01
  bastion1 --22/tcp--> backup01
  bastion1 --22/tcp--> bastion1
  bastion1 --22/tcp--> bastion2
  bastion1 --22/tcp--> filter01
  bastion1 --22/tcp--> kube01
  bastion1 --22/tcp--> mail01
  bastion1 --22/tcp--> monitor
  bastion1 --22/tcp--> oximap01
  bastion1 --22/tcp--> oxoidc01
  bastion1 --22/tcp--> sftp
  bastion1 --22/tcp--> webfront01
  bastion1 --22/tcp--> worker01
  bastion1 --22/tcp--> worker02
  bastion2 --22/tcp--> backup01
  bastion2 --22/tcp--> bastion1
  bastion2 --22/tcp--> bastion2
  bastion2 --22/tcp--> filter01
  bastion2 --22/tcp--> kube01
  bastion2 --22/tcp--> mail01
  bastion2 --22/tcp--> monitor
  bastion2 --22/tcp--> oximap01
  bastion2 --22/tcp--> oxoidc01
  bastion2 --22/tcp--> sftp
  bastion2 --22/tcp--> webfront01
  bastion2 --22/tcp--> worker01
  bastion2 --22/tcp--> worker02
  filter01 --10025/tcp--> mail01
  internet --110/tcp--> mail01
  internet --143/tcp--> mail01
  internet --22/tcp--> bastion1
  internet --22/tcp--> bastion2
  internet --22/tcp--> sftp
  internet --25/tcp--> mail01
  internet --4190/tcp--> mail01
  internet --443/tcp--> backup01
  internet --443/tcp--> mail01
  internet --443/tcp--> monitor
  internet --443/tcp--> oximap01
  internet --443/tcp--> oxoidc01
  internet --443/tcp--> webfront01
  internet --465/tcp--> mail01
  internet --587/tcp--> mail01
  internet --80/tcp--> backup01
  internet --80/tcp--> mail01
  internet --80/tcp--> monitor
  internet --80/tcp--> oximap01
  internet --80/tcp--> oxoidc01
  internet --80/tcp--> webfront01
  internet --993/tcp--> mail01
  internet --995/tcp--> mail01
  kube01 --10250/tcp--> worker01
  kube01 --10250/tcp--> worker02
  kube01 --2379-2380/tcp--> worker01
  kube01 --2379-2380/tcp--> worker02
  kube01 --5001/tcp--> worker01
  kube01 --5001/tcp--> worker02
  kube01 --51820-51821/udp--> worker01
  kube01 --51820-51821/udp--> worker02
  kube01 --6443/tcp--> worker01
  kube01 --6443/tcp--> worker02
  kube01 --8472/udp--> worker01
  kube01 --8472/udp--> worker02
  mail01 --10024/tcp--> filter01
  mail01 --110/tcp--> mail01
  mail01 --143/tcp--> mail01
  mail01 --22/tcp--> backup01
  mail01 --22/tcp--> bastion1
  mail01 --22/tcp--> bastion2
  mail01 --22/tcp--> filter01
  mail01 --22/tcp--> kube01
  mail01 --22/tcp--> mail01
  mail01 --22/tcp--> monitor
  mail01 --22/tcp--> oximap01
  mail01 --22/tcp--> oxoidc01
  mail01 --22/tcp--> sftp
  mail01 --22/tcp--> webfront01
  mail01 --22/tcp--> worker01
  mail01 --22/tcp--> worker02
  mail01 --25025/tcp--> mail01
  mail01 --3306-3326/tcp--> backup01
  mail01 --4190/tcp--> mail01
  mail01 --783/tcp--> filter01
  mail01 --8983/tcp--> oxoidc01
  mail01 --993/tcp--> mail01
  mail01 --995/tcp--> mail01
  monitor --0/icmp--> backup01
  monitor --0/icmp--> bastion1
  monitor --0/icmp--> bastion2
  monitor --0/icmp--> filter01
  monitor --0/icmp--> kube01
  monitor --0/icmp--> mail01
  monitor --0/icmp--> monitor
  monitor --0/icmp--> oximap01
  monitor --0/icmp--> oxoidc01
  monitor --0/icmp--> sftp
  monitor --0/icmp--> webfront01
  monitor --0/icmp--> worker01
  monitor --0/icmp--> worker02
  monitor --10250/tcp--> kube01
  monitor --10250/tcp--> worker01
  monitor --10250/tcp--> worker02
  monitor --22/tcp--> backup01
  monitor --22/tcp--> bastion1
  monitor --22/tcp--> bastion2
  monitor --22/tcp--> filter01
  monitor --22/tcp--> kube01
  monitor --22/tcp--> mail01
  monitor --22/tcp--> monitor
  monitor --22/tcp--> oximap01
  monitor --22/tcp--> oxoidc01
  monitor --22/tcp--> sftp
  monitor --22/tcp--> webfront01
  monitor --22/tcp--> worker01
  monitor --22/tcp--> worker02
  monitor --3306-3326/tcp--> backup01
  monitor --3306/tcp--> mail01
  monitor --5666/tcp--> backup01
  monitor --5666/tcp--> bastion1
  monitor --5666/tcp--> bastion2
  monitor --5666/tcp--> filter01
  monitor --5666/tcp--> kube01
  monitor --5666/tcp--> mail01
  monitor --5666/tcp--> monitor
  monitor --5666/tcp--> oximap01
  monitor --5666/tcp--> oxoidc01
  monitor --5666/tcp--> sftp
  monitor --5666/tcp--> webfront01
  monitor --5666/tcp--> worker01
  monitor --5666/tcp--> worker02
  monitor --6443/tcp--> kube01
  monitor --8000/tcp--> mail01
  monitor --873/tcp--> mail01
  monitor --8983/tcp--> oxoidc01
  monitor --9080/tcp--> backup01
  monitor --9080/tcp--> mail01
  monitor --9080/tcp--> monitor
  monitor --9080/tcp--> oximap01
  monitor --9080/tcp--> oxoidc01
  monitor --9080/tcp--> webfront01
  monitor --9100/tcp--> backup01
  monitor --9100/tcp--> bastion1
  monitor --9100/tcp--> bastion2
  monitor --9100/tcp--> filter01
  monitor --9100/tcp--> kube01
  monitor --9100/tcp--> mail01
  monitor --9100/tcp--> monitor
  monitor --9100/tcp--> oximap01
  monitor --9100/tcp--> oxoidc01
  monitor --9100/tcp--> sftp
  monitor --9100/tcp--> webfront01
  monitor --9100/tcp--> worker01
  monitor --9100/tcp--> worker02
  monitor --9154/tcp--> mail01
  monitor --9306-9326/tcp--> backup01
  monitor --9306/tcp--> mail01
  monitor --9854/tcp--> oxoidc01
  monitor --9900/tcp--> mail01
  oximap01 --3306-3326/tcp--> backup01
  oximap01 --3306/tcp--> mail01
  oximap01 --5705/tcp--> oximap01
  oximap01 --5705/tcp--> oxoidc01
  oximap01 --783/tcp--> filter01
  oximap01 --873/tcp--> mail01
  oxoidc01 --3306-3326/tcp--> backup01
  oxoidc01 --3306/tcp--> mail01
  oxoidc01 --5705/tcp--> oximap01
  oxoidc01 --5705/tcp--> oxoidc01
  oxoidc01 --783/tcp--> filter01
  oxoidc01 --873/tcp--> mail01
  sftp --22/tcp--> mail01
  webfront01 --8000/tcp--> mail01
  webfront01 --8005/tcp--> mail01
  webfront01 --8009/tcp--> oximap01
  webfront01 --8009/tcp--> oxoidc01
  webfront01 --873/tcp--> mail01
  worker01 --10250/tcp--> kube01
  worker01 --10250/tcp--> worker02
  worker01 --2379-2380/tcp--> kube01
  worker01 --2379-2380/tcp--> worker02
  worker01 --5001/tcp--> kube01
  worker01 --5001/tcp--> worker02
  worker01 --51820-51821/udp--> kube01
  worker01 --51820-51821/udp--> worker02
  worker01 --6443/tcp--> kube01
  worker01 --6443/tcp--> worker02
  worker01 --8472/udp--> kube01
  worker01 --8472/udp--> worker02
  worker02 --10250/tcp--> kube01
  worker02 --10250/tcp--> worker01
  worker02 --2379-2380/tcp--> kube01
  worker02 --2379-2380/tcp--> worker01
  worker02 --5001/tcp--> kube01
  worker02 --5001/tcp--> worker01
  worker02 --51820-51821/udp--> kube01
  worker02 --51820-51821/udp--> worker01
  worker02 --6443/tcp--> kube01
  worker02 --6443/tcp--> worker01
  worker02 --8472/udp--> kube01
  worker02 --8472/udp--> worker01
```
## Architecture fonctionnelle

Vue par composants et flux fonctionnels.

![Schéma d'architecture fonctionnelle](../../static/img/architecture-fonctionnelle.excalidraw.png)

## Architecture stockage et backups

Description des données stockées et de la gestion des sauvegardes.  
Les services sans état ne sont pas représentés.  
Les états de service non sauvegardés peuvent être reconstruits.  

| Composant                      | Stockage           | Données                                                         | Backup                                                                 |
| ------------------------------ | ------------------ | --------------------------------------------------------------- | ---------------------------------------------------------------------- |
| Webmail backend (Open-Xchange) | MySQL (2 réplicas) | Comptes locaux, autres service (agenda, carnet d'adresse, …), … | `mysqldump` et `kopia` (1/j)                                           |
| API                            | MySQL (2 réplicas) | Domaines                                                        | `mysqldump` et `kopia` (1/j)                                           |
| cert-manager                   | Filesystem         | certificats, fragments de conf NGINX, postfix, dovecot          | ❌                                                                     |
| Messagerie (OIDC)              | MySQL (2 replicas) | Sessions ProConnect                                             | `mysqldump` et `kopia` (1/j)                                           |
| Mail server (Postfix)          | Filesystem         | Domaines                                                        | ❌                                                                     |
| Mail server (Postfix)          | MySQL (2 réplicas) | alias, relay                                                    | `mysqldump` et `kopia` (1/j)                                           |
| IMAP server (Dovecot)          | Filesystem         | emails, dossiers, …                                             | `rsync` 1/h et `kopia` (1/j)                                           |
| IMAP server (Dovecot)          | MySQL (2 réplicas) | comptes                                                         | `mysqldump` et `kopia` (1/j)                                           |
| Indexation Solr (Dovecot)      | Filesystem         | indexations du contenu des mails (full-text)                    | ❌                                                                     |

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
