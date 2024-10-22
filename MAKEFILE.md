# Documentation d'Onboarding pour Makefile

## Vue d'ensemble
Ce Makefile est conçu pour faciliter les opérations Terraform. Il utilise une directive `include` pour être modulaire et facilement extensible. Cela permet aux utilisateurs d'ajouter de nouveaux processus en ajoutant simplement leurs fichiers Makefile dans le répertoire `makefiles`.

## Structure
- **Makefile Principal**: Le Makefile principal qui inclut d'autres Makefiles du répertoire `makefiles`.
- **Répertoire makefiles**: Contient des Makefiles individuels pour cibler des providers pour l'infrastructure.

## Comment Ajouter un Nouveau Processus
1. **Créer un Nouveau Makefile**:
	- Naviguez vers le répertoire `makefiles`.
	- Créez un nouveau Makefile pour votre processus. Par exemple, `new_process.mk`.

2. **Définir Votre Processus**:
	- Dans votre nouveau Makefile, définissez les cibles et les commandes nécessaires pour votre processus.
	- Exemple:
	  ```makefile
	  .PHONY: new_process
	  new_process:
			@echo "Exécution du nouveau processus"
			# Ajoutez vos commandes ici
	  ```

3. **Inclure Votre Makefile**:
	- Assurez-vous que le Makefile principal inclut tous les Makefiles du répertoire `makefiles`.
	- Exemple dans le Makefile principal:
	  ```makefile
	  include makefiles/*.mk
	  ```

4. **Exécuter Votre Processus**:
	- Vous pouvez maintenant exécuter votre nouveau processus en utilisant la commande `make`.
	- Exemple:
	  ```sh
	  make new_process
	  ```

## Meilleures Pratiques
- **Modularité**: Gardez chaque processus dans un Makefile séparé pour maintenir la modularité.
- **Nommage**: Utilisez des noms descriptifs pour vos Makefiles et cibles afin d'éviter les conflits et d'améliorer la lisibilité.
- **Documentation**: Documentez chaque Makefile et ses cibles pour aider les autres utilisateurs à comprendre son objectif et son utilisation.

En suivant ces étapes, vous pouvez facilement étendre les fonctionnalités du Makefile et intégrer de nouveaux processus sans difficulté.