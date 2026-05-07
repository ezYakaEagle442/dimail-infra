from ansible.plugins.vars import BaseVarsPlugin
# import ansible.inventory

# magie noire à ne pas retirer, cela permet de charger dimail_code 2 lignes plus bas
import sys, os
sys.path.append(os.getcwd() + '/vars_plugins')
# fin de la magie noire

import dimail_code
res = {
    'dimail_code': { f.__name__: f for f in dimail_code.__all__ }
}

class VarsModule(BaseVarsPlugin):
    def get_vars(self, loader, path, entities, cache=True):
        global res
        return res

