 Documentation du Makefile

Ce `Makefile` est utilisé pour automatiser diverses tâches liées à la gestion de l'infrastructure avec Terraform et Ansible. Voici une explication des différentes cibles et comment les utiliser.

## Prérequis

Avant d'utiliser le `Makefile`, assurez-vous que les variables d'environnement suivantes sont définies :

- `DIMAIL_ENV` : Environnement cible (par exemple, `ovhprod`, `ovhdev`, `osdev`, `osdev2`, `osprod`).
- `DIMAIL_HOSTING` : Hôte cible (par exemple, `ovh`, `outscale`).

## Cibles Principales

### default

La cible par défaut est `check`.

```sh
make
```

#### init
Initialise Terraform pour l'hôte spécifié.

```sh
make init
```

#### plan
Génère un plan Terraform pour l'hôte spécifié.

```sh
make plan
```

#### init-upgrade
Initialise et met à jour Terraform pour l'hôte spécifié.

```sh
make init-upgrade
```

#### beauty
Formate et vérifie le code Terraform pour l'hôte spécifié.

```sh
make beauty
```

#### Cibles Spécifiques

##### init_ovh
Initialise Terraform pour OVH.

```sh
make init_ovh
```

##### init_outscale
Initialise Terraform pour Outscale.

```sh
make init_outscale
```

##### init-upgrade_ovh
Initialise et met à jour Terraform pour OVH.

```sh
make init-upgrade_ovh
```

##### init-upgrade_outscale
Initialise et met à jour Terraform pour Outscale.

```sh
make init-upgrade_outscale
```

##### plan_ovh
Génère un plan Terraform pour OVH.

```sh
make plan_ovh
```

##### plan_backend
Génère un plan Terraform pour le backend OVH.

```sh
make plan_backend
```

##### plan_network
Génère un plan Terraform pour le réseau OVH.

```sh
make plan_network
```

##### plan_vms
Génère un plan Terraform pour les VMs OVH.

```sh
make plan_vms
```

##### plan_outscale
Génère un plan Terraform pour Outscale.

```sh
make plan_outscale
```

##### apply_backend
Applique les changements Terraform pour le backend OVH.

```sh
make apply_backend
```

##### apply_network
Applique les changements Terraform pour le réseau OVH.

```sh
make apply_network
```

##### apply_vms
Applique les changements Terraform pour les VMs OVH.

```sh
make apply_vms
```

##### apply_outscale
Applique les changements Terraform pour Outscale.

```sh
make apply_outscale
```

##### destroy_ovh
Détruit les ressources Terraform pour OVH.

```sh
make destroy_ovh
```

##### destroy_outscale
Détruit les ressources Terraform pour Outscale.

```sh
make destroy_outscale
```

##### beauty_outscale
Formate et vérifie le code Terraform pour Outscale.

```sh
make beauty_outscale
```

##### beauty_ovh
Formate et vérifie le code Terraform pour OVH.

```sh
make beauty_ovh
```

##### beauty_backend
Formate et vérifie le code Terraform pour le backend OVH.

```sh
make beauty_backend
```

##### beauty_network
Formate et vérifie le code Terraform pour le réseau OVH.

```sh
make beauty_network
```

##### beauty_vms
Formate et vérifie le code Terraform pour les VMs OVH.

```sh
make beauty_vms
```

#### Cibles de Vérification
##### check
Vérifie que les variables d'environnement sont correctement définies et que le répertoire d'environnement existe.

```sh
make check
```

##### check_beauty
Vérifie que tflint est installé (actuellement non implémenté).

```sh
make check_beuaty
```

#### Tests
##### test
Exécute les tests Python.

##### python_test
Exécute les tests Python pour les plugins Ansible.

```sh
make python_test
```

##### Utilisation
Pour utiliser le Makefile, exécutez simplement les commandes make suivies de la cible souhaitée. Par exemple :

Assurez-vous que les variables d'environnement `DIMAIL_ENV` et `DIMAIL_HOSTING` sont correctement définies avant d'exécuter les commandes.