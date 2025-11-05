# Intégration OpenID

## Intégration OpenID classique
La configuration permet l'exploitation d'un fournisseur d'identité directement avec les capacités de Keycloak.

Le diagramme ci-dessous représente les grandes lignes du fonctionnement:

![Schéma d'architecture de l'authentification openid native](../../static/img/architecture-openid.excalidraw.png)
> Le client doit être configuré en code flow et le claim portant l'email doit être porté dans l'id_token.

## Intégration ProConnect
L'intégration OpenID classique oblige une correspondance stricte entre le claim fourni par le fournisseur d'identité
Le module `dimail-oidc` permet d'exploiter proconnect pour authentifier les utilisateurs en apportant plus de flexibilité dans la gestion des identités.

Le module se base sur la notion d'identités de `dimail-api` pour permettre à un utilisateur d'accéder à de multiples mailboxes à partir de la même identité pro-connect.  
Ce besoin est venu de la nécessité de fournir aux utilisateurs proconnectés sur leur domaine l'accès à d'autres mailboxes que celle transmise par leur fournisseur d'identité.

![Schéma d'architecture de l'authentification dimail-oidc](../../static/img/architecture-dimail-oidc.excalidraw.png)
