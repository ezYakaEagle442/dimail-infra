from dimail_code.cert_info import cert_info
from dimail_code.ovh import (
    ox8_access_for_ovh,
    kube_apps_for_ovh,
    kube_app_facts_for_ovh,
)
from dimail_code.fail2ban import list_ignoreip, fail2ban_config
from dimail_code.oidc_config import oidc_config, kube_oidc_config
from dimail_code.kube import kubes_info
from dimail_code.platform import (
    all_platform_ips,
)

__all__ = [
    all_platform_ips,
    cert_info,
    fail2ban_config,
    kube_app_facts_for_ovh,
    kube_apps_for_ovh,
    kube_oidc_config,
    kubes_info,
    list_ignoreip,
    oidc_config,
    ox8_access_for_ovh,
]
