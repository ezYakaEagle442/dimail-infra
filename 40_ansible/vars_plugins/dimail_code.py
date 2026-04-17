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
#        self._display.display("Je joue le vars_plugin")
#        res = {}
#        for f in dimail_code.__all__:
#            if f.__name__ == "ox8_kube_apps":
#                def closure(groups):
#                    return f(entities, groups)
#                res[f.__name__] = closure
#            else:
#                res[f.__name__] = f
#        return { 'dimail_code': res }
        global res
        return res
#        print("Analyse...")
#        for entity in entities:
#            if isinstance(entity, ansible.inventory.group.Group):
#                print(f"Le groupe {entity.name}")
#            elif isinstance(entity, ansible.inventory.host.Host):
#                print(f"Le host {entity.name}")
#            else:
#                print(f"** Pour {entity}: {entity.name}")
#                t = type(entity)
#                print(f"Mon type: {t}")
#                d = entity.__dict__
#                for k in d.keys():
#                    print(f"J'ai {k}")
#                d = t.__dict__
#                for k in d.keys():
#                    print(f"Mon type a {k}")
#
#        res = {}
#        for f in dimail_code.__all__:
#            if f.__name__ == "ox8_kube_apps":
#                def closure(**args):
#                    return f(entities, **args)
#                res[f.__name__] = closure
##                res[f.__name__] = lambda **args: return f(entities, **args)
#            else:
#                res[f.__name__] = f
#        return res
##        return {
##            'dimail_code': { f.__name__: f for f in dimail_code.__all__ }
##        }
