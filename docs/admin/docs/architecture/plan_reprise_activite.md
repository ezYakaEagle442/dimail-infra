# Plan de reprise d'activité
Ce document détaille 3 stratégies exploitables pour remettre en activité une plateforme, selon les problèmes qu'elle rencontre

## I. Reconstruction d'une machine
Ce scénario intervient dans le cas où une machine n'assure plus le fonctionnement qu'on attend d'elle et que les tentatives de réparation n'ont pas donné le résultat attendu.
Avant d'envisager ce scénario, il faut d'abord tenter de réparer la machine par une analyse manuelle du problème, et idéalement avoir une idée précise des raisons pour lesquelles
une reconstruction donnerait le résultat escompté

### Reconstruction d'une machine vierge
Voici quelques commandes qui permettent de reconstruire une machine à blanc:
```bash
$ cd /path/to/dimail-infra
$ source /path/to/dimail-infra-config/.env.<platform>
$ make init
$ cd 30_<provider>/
$ tofu -var-file=/path/to/dimail-infra-config/env-<provider>/<architecture>.tfvars -replace=<nom_de_la_machine>
```

Pour identifier la machine, il faut lister le nom des ressources du state terraform:
```bash
$ tofu state list | grep nom_de_la_machine
```

> Les noms de ressources tofu comportent des guillements doubles. Pensez à protéger ces noms avec des guillemets simples.

### Reconfiguration de la machine vierge
```bash
$ cd /path/to/dimail-infra
$ source /path/to/dimail-infra-config/.env.<platform>
$ cd 40_ansible
$ ansible-playbook playbook.yml
```
## II. Migration sur la région backup
Ce scénario consiste à reconstituer la plateforme dans une autre région de l'hébergeur lorsque le fonctionnement de la région principale est durablement altéré.
Ceci implique que les APIs de l'hébergeur sont toujours accessibles.

### Reconfiguration de l'architecture
À partir du fichier `/path/to/dimail-infra-config/env-<platform>/<architecture.tf>`, il faut resituer les machines de la région `main` sur la région `backup`.
Lors de cette relocalisation, il faut également rattacher les volumes de sauvegarde sur les machines à la place du rattachement d'origine du volume de la région `main`.

```bash
$ cd /path/to/dimail-infra
$ source /path/to/dimail-infra-config/.env.<platform>
$ make init
$ make plan     # permet de vérifier la cohérence de la nouvelle configuration en listant les modifications envisagées
$ make apply    # entérine la mise en œuvre
```

### Reconfiguration des machines vierges
```bash
$ cd /path/to/dimail-infra
$ source /path/to/dimail-infra-config/.env.<platform>
$ cd 40_ansible
$ ansible-playbook playbook.yml
```

## III. Reconstruction à partir des sauvegardes
Ce scénario est le plus pessimiste, mais permet toutefois de limiter les pertes de données à 24h (temps de backup) en repartant sur un hébergement éventuellement totalement distinct.
Il permet de reprendre l'activité «à vide», c'est à dire que les utilisateurs retrouvent un environnement vierge (à l'exception des calendriers/contacts), mais sont capables de recevoir et envoyer des emails.
### Reconstruction de l'architecture sur un autre hébergement
Les fichiers d'architecture de chaque provider sont très ressemblants, toutefois il se peut que quelques différences interviennent, notamment au niveau du stockage et de la déclaration des réseaux.
Pour éviter certaines complexités, il faut essayer de conserver l'architecture d'origine, surtout en ce qui concerne l'hébergement des mails et des bases de données.

> Il est nécessaire de préserver les paramètres des machines, comme les liens SQL, la structure des `imap_store`/`imap_front`, les paramètres en lien avec OpenXchange (`ox_*`, `kube_apps`).

Une fois l'architecture souhaitée écrite, il faut l'appliquer:
```bash
$ cd /path/to/dimail-infra
$ source /path/to/dimail-infra-config/.env.<platform>
$ make init
$ make plan     # permet de vérifier la cohérence de la nouvelle configuration en listant les modifications envisagées
$ make apply    # entérine la mise en œuvre
```

Une fois la plateforme démarrée, il faut la configurer:
```bash
$ cd /path/to/dimail-infra
$ source /path/to/dimail-infra-config/.env.<platform>
$ cd 40_ansible
$ ansible-playbook playbook.yml
```

Lors de cette configuration, il faut veiller à ne pas démarrer les services dovecot / smtp (grâce à la variable ansible `services_state`) afin d'éviter que les mails en cours de transport en soient rejetés.

#### Restauration kopia
Pour chaque `imap_store` et `backup_sql`, il faut restaurer les fichiers à partir des sauvegardes kopia.
La priorité peut être donnée à `backup_sql` car c'est par la reconstitution des serveurs SQL que le fonctionnement primaire de l'infrastructure pourra être assuré.

```
$ export KOPIA_PASSWORD=<redacted>
$ kopia repository connect s3 \
      --bucket=<bucket>
      --access-key=<access_key>
      --secret-access-key=<secret_access_key>
      --endpoint=<endpoint>

$ kopia snapshot ls        # lister les snapshots
$ kopia restore <id_snapshot>
```

##### Restauration mysql
Comme indiqué précédemment, ces restaurations doivent être effectuées sur la machine analogue à l'ancienne plateforme.
```
zcat /path/to/sqldump.gz | mysql -u root -p<password>
```

##### Restauration maildir
Les arborescences imap peuvent venir se superposer sur les nouveaux répertoires créés, toutefois cela aura comme impact de casser les indexes de dovecot.
Comme ceux-ci devront de toute façon être reconstruits pour reconstituer la recherche rapide, la conséquence est donc temporaire et minime.

Réindexer tous les utilisateurs
```
doveadm fts rescan -A \*
doveadm index -A \*
```

Réindexer un utilisateur en particulier
```
doveaidm fts rescan -u <email@utilisateur> \*
doveadm index -u <email@utilisateur> \*
```
