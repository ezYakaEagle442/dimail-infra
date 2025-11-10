from dimail_code.cert_info import cert_info
from dimail_code.ovh import (
    ox8_access_for_ovh,
    kube_apps_for_ovh,
    kube_app_facts_for_ovh,
)
from dimail_code.fail2ban import list_ignoreip
from dimail_code.oidc_config import oidc_config, kube_oidc_config
from dimail_code.kube import kubes_info
from dimail_code.platform import (
    all_platform_ips,
)

__all__ = [
    ox8_access_for_ovh,
    kube_apps_for_ovh,
    kube_app_facts_for_ovh,
    cert_info,
    list_ignoreip,
    oidc_config,
    kube_oidc_config,
    kubes_info,
    all_platform_ips,
]
