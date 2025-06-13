from ansible.plugins.vars import BaseVarsPlugin
from .cert_info import cert_info
from .ovh import ox8_access_for_ovh 

def toto(nom):
    return f"non tu t'appelles pas {nom} mais toto"

class VarsModule(BaseVarsPlugin):

    def get_vars(self, loader, path, entities, cache=True):
        # Injection de notre fonction dans le contexte
        return {
            'dimail_code': {
                'toto': toto,
                'ox8_access_for_ovh': ox8_access_for_ovh,
                'cert_info': cert_info, 
            }
        }
