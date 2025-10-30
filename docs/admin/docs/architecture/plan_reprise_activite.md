# Plan de reprise d'activité
Ce document a pour objectif d'orienter les choix d'architecture pour faciliter la reprise d'activité dans l'éventualité d'un incident menant à l'indisponibilité définitive de la plateforme de messagerie.

## Recommandations d'architecture
Les conditions d'exécution des scénarios détaillés ci-dessous dépendent de deux hypothèses fortes dans l'architecture de l'infrastructure:
- les volumes de données doivent être séparés des volumes racine des instances.
- les instances destinées à la reprise d'activité doivent être situées dans une autre région de l'hébergeur, idéalement séparées géographiquement.
- une sauvegarde hors-site doit être mise en place pour satisfaire les exigences de reprise

Voici une liste de préconisations pour le découpage des volumes, leur rôle dans le 

| role de l'instance    | chemin                             | données                    |
|-----------------------|------------------------------------|----------------------------|
| smtp, mx              | /var/spool/postfix                 | queues postfix             |
| cert_manager          | /opt/certs                         | certificats ssl            |
| sql_master            | /var/mysql                         | bases de données           |
| imap_store            | /var/mail                          | contenu des mailboxes      |
| solr                  | /var/solr                          | indexation de la recherche |
| imap_store imap_front | /var/log/mail                      | journaux d'activité imap   |
| smtp mx mail_filter   | /var/log/mail                      | journaux d'activité smtp   |
| webfront              | /var/log                           | journaux du reverse proxy  |
| backup_sql            | /backup/mysql/<instance répliquée> | bases de données           |
| backup_mail           | /backup/mail/<instance répliquée>  | mailboxes                  |

## Scénarios
### reconstruction d'une machine défaillante
Ce scénario répond aux situations où le système d'une machine n'est plus opérationnel au point qu'il n'est pas possible d'intervenir pour la réparer.
#### Exigences
- Les volumes de données importants doivent être séparés du volume racine de la machine
- Ce scénario impose qu'il n'y ait pas de modification dans l'inventaire de la plateforme

OpenTofu permet la reconstruction d'une machine avec la directive `--replace`, par exemple:
```
tofu -chdir=./30_<provider> apply -var-file=${DIMAIL_CONFIG_PATH}/env-${DIMAIL_ENV}/<inventory>.tfvars --replace="<ressource>"
```
Plusieurs machines peuvent être détruites et reconstruites dans la même opération avec la mécanique `taint`. Il convient ensuite de rejouer la totalité du playbook ansible pour propager les nouvelles variables de la machines (changement d'adresse IP)

> __Il est recommandé de préserver les volumes et les adresses IP publiques dans ce scénario pour une retour rapide à la normale.__

### reconstruction de la plateforme à partir des données de réplication
#### Exigences
Ce scénario intervient dans le cas d'une défaillance généralisée de la zone d'hébergement et suppose l'existence d'une machine synchronisée au sein d'une autre zone d'hébergement
- Il implique que chaque instance `imap_store` soit ciblée par la propriété `backup_mail_src` sur une instance avec le rôle `backup_mail`
- Il implique également que chaque instance `sql_master` soit ciblée par au moins une instance ayant le rôle `backup_sql`
- Il est nécessaire que les volumes contenant les données mysql / mail soient disposés dans un volume dédié permettant leur réattribution

#### Réalisation
Ce scénario nécessite de déplacer les instances de l'inventaire initialement présent dans la zone primaire vers la zone de réplication.
Lors de ce déplacement, il faut attacher les volumes de la zone de réplication à la place des volumes initialement associés aux machines d'origine.

##### Volume de mail
Ces volumes, initialement rattachés à des instances `backup_mail` doivent être rattachés aux nouvelles instances `imap_store`.

```tfvars

```

Il n'est pas prévu de répliquer l'indexation de la recherche des mails, 
Si l'hébergeur le permet, il est préférable de conserver les adresses IP publiques, car cela entrainement beaucoup moins de perturbations sur la
disponibilité du service. Le cas échéant, les enregistrements DNS seront renouvelés avec les nouvelles adresses fournies par l'hébergeur, entrainement 
quelques problématiques de propagation DNS:

Il convient ensuite de rejouer la totalité du playbook ansible pour réinstaller les services. Des rôles ansible spécifiques permettent de reprendre les volumes à chaud.

> __Dans ce scénario, la zone backup devient la nouvelle zone de production, il faut remettre en place un dispositif de réplication le plus rapidement possible une fois le service revenu à la normale.__

### Reconstruction de la plateforme à partir des sauvegardes froides

