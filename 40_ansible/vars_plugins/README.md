### Qu'est ce que c'est ?
les `vars_plugins` permettent d'injecter des variables. Il se trouve que (sans doute par mégarde) lorsque nous injectons des fonctions, elles sont parfaitements fonctionnelles et utilisables dans Ansible.

Face à la recrudescence des accidents de travail liés à la syntaxe Jinja 2, nous avons décidé collectivement de prendre le risque de l'émancipation pour un usage qui n'est pas vraiment documenté, à nos risques et périls.

l'implémentation actuel produit une variable unique `dimail_code` qui contient un dictionnaire populé automatiquement par toutes les fonctions importées depuis le module `dimail_code` présent dans ce répertoire.

### Je veux ajouter une fonction
1. J'écris ma fonction dans un fichier tout neuf dans le répertoire `dimail_code`
2. J'importe ma fonction dans `__init__.py` et je l'ajoute à `__all__`
3. ...
4. profit !

### Pour l'utiliser
Admettons que la fonction s'appelle `coin` et qu'elle admette un paramètre `pan`, il suffit alors de l'utiliser dans n'importe quel template Jinja:

```yaml
ma_var_magique: "{{ dimail_code.foo(bar) }}"
```
