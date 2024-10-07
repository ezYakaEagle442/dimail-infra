---
sidebar_position: 3
sidebar_label: Git & Kanban
---

# Pratiques Git & Kanban

## Git

### Pull Requests

Lorsque vous développez une nouvelle fonctionnalité / touchez au code, l'usage général est de :

1. Créer sa branche à partir de ```main```.
2. Avant de faire une *pull request*, faites un rebase de ```main``` sur votre branche pour actualiser votre branche.
3. Résolvez les potentiels conflits.
4. Faites un pull Request et sélectionnez un correcteur.

![test](../../static/img/git_reviewer.png)

5. Faites vos corrections sur les remarques faites à propos de votre code.
6. Réitérez jusqu'à ce qu'un merge soit validé.

### Nommage

Pas de convention n'a été établi pour le moment.

## Kanban

[Lien du Kanban](https://github.com/orgs/etalab/projects/23/views/1)

Il y a actuellement 5 colonnes :
- Backlog (on y note les demandes qui nous remontent des utilisateurs / du support / du client)
- Planifié (Les tâches qu'on a validé et que l'on se prépare à faire)
- En cours
- En revue
- Réalisé et Déployé en prod

Lorsque vous créez un ticket, pensez-bien à le passer en *issue*, en sélectionnant le projet **Infra-mail-dgf**.
Sélectionnez ensuite des tags correspondant à la nature de la tâche ainsi que les personnes qui à priori se chargeront de l'effectuer.

![test](../../static/img/task_tags.png)

Ce Kanban est régulièrement relu lors des réunions de backlog review 2 fois par semaine. Il est donc important qu'il soit tenu à jour.