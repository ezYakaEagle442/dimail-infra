# **Dossier d'Architecture Technique**  

## **1. Introduction et Objectifs du Produit**  

### **Contexte**  
Dans un monde où la communication est essentielle pour la collaboration et l'échange, notre service de messagerie électronique vise à fournir une solution moderne, sécurisée et flexible. Ce produit s'inscrit dans une démarche stratégique d'indépendance technologique et de maîtrise des coûts, en s'appuyant sur des technologies open-source reconnues.  

### **Objectifs**  
- Offrir un service de messagerie électronique fiable et performant, adapté aux exigences actuelles.  
- Garantir une transparence totale grâce à l'utilisation exclusive de technologies open-source.  
- Fournir une solution personnalisable et évolutive en fonction des besoins des utilisateurs.  
- Assurer la sécurité des communications tout en optimisant les coûts d'exploitation.  

### **Indicateurs de succès**  
- Disponibilité du service supérieure à 99,9 %.  
- Capacité à intégrer des fonctionnalités spécifiques selon les besoins utilisateurs.  
- Réduction des coûts d’infrastructure par rapport à des solutions propriétaires comparables.  


## **2. Moyens mis en œuvre**  

### **Architecture Fonctionnelle**  
Notre service repose sur une architecture modulaire intégrant des outils open-source pour assurer la gestion des courriels, la sécurité, le stockage, et la surveillance des performances.  

### **Architecture Technique**  

![Schéma d'architecture technique](../../static/img/architecture-technique.excalidraw.png)

#### **1. Infrastructure automatisée avec Terraform**  
Terraform, en tant qu'outil d’Infrastructure as Code (IaC), est au cœur de notre stratégie de déploiement. Il permet de :  
- Provisionner automatiquement les machines virtuelles, les réseaux et les systèmes de stockage.  
- Maintenir une cohérence entre les environnements (cloud public, cloud privé, hybride).  
- Centraliser la gestion de l’infrastructure, facilitant la traçabilité et les mises à jour.  

#### **2. Configuration des services avec Ansible**  
Après le provisionnement, Ansible intervient pour :  
- Installer et configurer les logiciels open-source (serveurs de messagerie, bases de données, etc.).  
- Appliquer des configurations standardisées pour minimiser les erreurs.  
- Adapter les environnements en fonction des besoins spécifiques tout en garantissant leur stabilité.  

### **Contraintes et Décisions Technologiques**  
- **Choix de l’open-source** : Réduction des coûts, indépendance technologique et alignement avec les standards.  
- **Automatisation** : Besoin de réduire le temps et les efforts liés aux déploiements manuels.  
- **Interopérabilité** : Nécessité de s’adapter à des infrastructures variées.  


## **3. Comment ça marche**  

### **Diagrammes d’Architecture**  
![Schéma d'architecture fonctionnelle](../../static/img/architecture-fonctionnelle.excalidraw.png)

### **Objectifs des Flux WebAPI**  
- **Centralisation** : Offrir une interface unique pour gérer les différents assets du projet.  
- **Automatisation** : Permettre l’intégration avec d’autres outils ou scripts pour automatiser les opérations courantes.  
- **Traçabilité** : Assurer un suivi des actions administratives grâce à des logs et des réponses standardisées.  

#### **Fonctionnalités Principales**  
Nos flux WebAPI permettent :  
1. **Création, modification et suppression d’assets** :  
   - Exemples d’assets : boîtes aux lettres, groupes de distribution, certificats SSL, configurations réseau.  
   - Méthodes disponibles : `POST`, `PUT`, `DELETE`.  

2. **Consultation des états des assets** :  
   - Récupération des informations détaillées sur un asset (`GET /assets/{id}`).  
   - Vérification des états (ex. : actif, en maintenance).  

3. **Gestion des accès** :  
   - Attribution ou retrait des permissions pour les utilisateurs ou les groupes sur un asset donné.  

#### **Architecture et Fonctionnement**  

![Schéma d'architecture API](../../static/img/architecture-api.excalidraw.png)

### **Sécurité et Résilience**  
- Utilisation de certificats SSL/TLS pour sécuriser les échanges.  
- Réplication des données pour garantir une haute disponibilité.  
- Surveillance proactive grâce à des outils intégrés (ex. : Nagios, Prometheus, Grafana).
- Rapport d'érreur envoyé sur un flux de discussion `Tchap`.

### **Processus de déploiement et supervision**  
- **Déploiement** : Pipeline CI/CD pour automatiser les tests et la mise en production.  
- **Supervision** : Tableaux de bord pour surveiller les performances et détecter les anomalies.

## **4. Organisation et Structure du Code**  

### **Séparation du Code en Deux Parties**  
Afin de garantir une gestion claire et efficace de notre projet, nous avons séparé notre base de code en deux grandes parties, chacune dédiée à des responsabilités spécifiques :  

#### **1. Déploiement de l’infrastructure physique avec Terraform**  
La première partie du code est écrite en **Terraform**, un outil puissant d'Infrastructure as Code (IaC). Elle est utilisée pour :  
- **Concevoir le réseau** : Définir les sous-réseaux, les passerelles et les connexions entre les machines.  
- **Configurer l’adressage DNS** : Créer et gérer les noms de domaine et les enregistrements associés.  
- **Gérer les ports réseau** : Assurer l’ouverture ou la restriction des ports nécessaires pour les communications internes et externes.  

Cette partie garantit que l'infrastructure physique est provisionnée de manière standardisée, cohérente et reproductible.  

#### **2. Déploiement logiciel et configuration**  
La seconde partie concerne le déploiement et la configuration des logiciels nécessaires à notre service, tels que :  
- **Dovecot** : Gestion des protocoles IMAP/POP pour la consultation des courriels.  
- **Postfix** : Gestion de l’envoi et de la réception des courriels.  
- **Notre API** : Interface centralisée pour gérer les fonctionnalités du service.  
- **Open-Xchange** : Plateforme collaborative pour la gestion avancée des courriels, calendriers et tâches.  
- **Autres outils** : Installation et configuration de logiciels essentiels à la supervision et à la sécurité des services.  

Ces logiciels sont configurés pour assurer :  
- **La sécurité** : Chiffrement des communications, authentification robuste et gestion des permissions.  
- **Le bon fonctionnement des applicatifs** : Installation et paramétrage optimisés pour une performance maximale.  
- **La supervision** : Intégration d’outils de monitoring pour détecter et résoudre rapidement les anomalies.  

### **Gestion des Repositories et Sécurité du Code**  

#### **Partie Open-Source**  
Pour favoriser la collaboration et contribuer à l’écosystème open-source, nous avons rendu une partie de notre code publique. Ce code inclut principalement :  
- Les fichiers Terraform pour le déploiement d’infrastructure générique.  
- Les rôles Ansible utilisés pour configurer les services open-source sans secrets spécifiques.  

Ces éléments sont disponibles sur :  
- **GitLab MIM Libre** : Un dépôt public hébergé sur une plateforme libre.  
- **GitHub** : Pour augmenter la visibilité et faciliter les contributions de la communauté.  

#### **Partie Privée**  
La partie privée contient :  
- **Les configurations spécifiques** : Paramètres liés aux environnements internes ou aux besoins particuliers de nos clients.  
- **Les secrets** : Clés API, mots de passe, certificats et autres informations sensibles.  

Pour garantir leur confidentialité et leur sécurité, ce code est stocké dans un dépôt privé sur **GitLab MIM Libre**. Ce choix assure :  
- Un contrôle strict des accès.  
- La traçabilité des modifications apportées à ces éléments critiques.  

### **Avantages de cette Organisation**  
1. **Sécurité renforcée** : En isolant les secrets dans un dépôt privé, nous minimisons les risques de fuite d'informations sensibles.  
2. **Clarté et modularité** : La séparation des responsabilités entre infrastructure et logiciel facilite la maintenance et l’évolution du code.  
3. **Collaborations ouvertes** : Le dépôt public encourage la contribution de développeurs externes et renforce notre présence dans la communauté open-source.  
4. **Conformité** : Cette organisation est conforme aux bonnes pratiques de gestion de projets, respectant à la fois la transparence et les impératifs de confidentialité.  

### **Processus de Développement**  
- **CI/CD** : Une intégration continue (CI) garantit que les changements sont testés avant leur déploiement.  
- **Gestion des branches** : Les dépôts public et privé suivent une stratégie de gestion des branches synchronisée pour maintenir une cohérence globale.  
- **Audits réguliers** : Le code privé est audité périodiquement pour assurer le respect des normes de sécurité.  

En structurant ainsi notre base de code, nous combinons le meilleur des deux mondes : l'ouverture et la collaboration avec la communauté, tout en maintenant un haut niveau de
