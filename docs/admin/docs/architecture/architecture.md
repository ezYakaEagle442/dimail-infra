# Architecture

## Architecture technique

Découpage technique des environnements, réseaux, et instances.

![Schéma d'architecture technique](../../static/img/architecture-technique.excalidraw.png)

## Architecture fonctionnelle

Vue par composants et flux fonctionnels.
À noter que la quasi-totalité flux sont chiffrés (port TLS ou bien STARTTLS).

![Schéma d'architecture fonctionnelle](../../static/img/architecture-fonctionnelle.excalidraw.png)

## Architecture stockage et backups

Description des données stockées et de la gestion des sauvegardes.
Les services sans état ne sont pas représentés.

| Composant                      | Stockage           | Données                                                         | Backup                                    |
| ------------------------------ | ------------------ | --------------------------------------------------------------- | ----------------------------------------- |
| Webmail backend (Open-Xchange) | Filesystem         | cache, upload PJ, drive                                         | ❌                                         |
| Webmail backend (Open-Xchange) | MySQL (2 réplicas) | Comptes locaux, autres service (agenda, carnet d'adresse, …), … | `mysqldump` et `rclone` vers un bucket S3 |
| API                            | MySQL (1 réplica)  | Domaines                                                        | ❌                                         |
| cert-manager                   | Filesystem         | certificats, fragments de conf NGINX, postfix, dovecot          | ❌                                         |
| Mail server (Postfix)          | Filesystem         | Domaines                                                        | ❌                                         |
| Mail server (Postfix)          | MySQL (2 réplicas) | alias, relay                                                    | `mysqldump` et `rclone` vers un bucket S3 |
| IMAP server (Dovecot)          | Filesystem         | emails, dossiers, …                                             | `rclone` vers un bucket S3                |
| IMAP server (Dovecot)          | MySQL (2 réplicas) | comptes                                                         | `mysqldump` et `rclone` vers un bucket S3 |

## Architecture API

Responsabilité et flux fonctionnels de l'API.

![Schéma d'architecture API](../../static/img/architecture-api.excalidraw.png)
