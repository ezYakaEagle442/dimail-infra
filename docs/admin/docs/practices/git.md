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

### Documentation et diagrammes

Nous utilisons 2 outils pour créer, éditer et versionner nos diagrammes et autres dessins libres sur git :

* [Mermaid](http://mermaid.js.org/) pour les diagrammes dans un format supporté, en particulier les diagrammes séquence;
* [Excalidraw](https://excalidraw.com/) et son option de sauvegarde en `.png` avec sources intégrées (`Embed Source`) pour les diagrammes plus complexes et dessins libres.

Cette combinaison d'outils nous permet :

* De stocker les diagrammes dans notre dépôt de code, garantissant leur cohérence avec le reste de la documentation;
* D'éviter la dualité code source/image exportée grace à un fichier unique par diagramme, garantissant la cohérence et facilitant les modifications ultérieures;
* De couvrir la plupart des cas d'usage avec deux outils flexibles : un orienté diagram as code et l'autre dessin libre;
* De minimiser le temps de montée en compétence de l'équipe en utilisant des outils légers, intuitifs, et bien documentés;
* D'afficher les diagrammes dans GitLab (nativement) et dans Docusaurus (avec un plugin);
* De créer et d'éditer des diagrammes hors-ligne (en installant Excalidraw comme PWA) ou bien directement dans un éditeur au moyen de plugins, par exemple [markdown-mermaid](https://marketplace.visualstudio.com/items?itemName=bierner.markdown-mermaid) et [excalidraw-editor](https://marketplace.visualstudio.com/items?itemName=pomdtr.excalidraw-editor) pour VSCode;

## Kanban

[Lien du Kanban](https://github.com/orgs/numerique-gouv/projects/3)

Il y a actuellement 5 colonnes :
- Backlog (on y note les demandes qui nous remontent des utilisateurs / du support / du client)
- Planifié (Les tâches qu'on a validé et que l'on se prépare à faire)
- En cours
- En revue
- Réalisé et Déployé en prod

Lorsque vous créez un ticket, pensez-bien à le passer en *issue*, en sélectionnant le projet **dimail-infra**.
Sélectionnez ensuite des tags correspondant à la nature de la tâche ainsi que les personnes qui à priori se chargeront de l'effectuer.

![test](../../static/img/task_tags.png)

Ce Kanban est régulièrement relu lors des réunions de backlog review 2 fois par semaine. Il est donc important qu'il soit tenu à jour.
