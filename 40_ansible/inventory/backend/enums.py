import enum

class MetaEnum(enum.EnumMeta):
    def __contains__(cls, item):
        try:
            cls(item)
        except ValueError:
            return False
        return True


class BaseEnum(enum.Enum, metaclass=MetaEnum):
    def __repr__(self):
        return self.value
    def __str__(self):
        return self.value
    pass

@enum.verify(enum.UNIQUE)
class Role(str, BaseEnum):
    Main =        "main"
    ApiServer =   "api_server"
    BackupMail =  "backup_mail"
    BackupSql =   "backup_sql"
    Bastion =     "bastion"
    CertManager = "cert_manager"
    CertUser =    "cert_user"
    ImapFront =   "imap_front"
    ImapStore =   "imap_store"
    Keycloak =    "keycloak"
    LdapServer =  "ldap_server"
    MailFilter =  "mail_filter"
    Monitor =     "monitor"
    MX =          "mx"
    OX =          "ox"
    Smtp =        "smtp"
    Solr =        "solr"
    SqlMaster =   "sql_master"
    Webfront =    "webfront"
    Kube =        "kube"
    KubeWorker =  "kube_worker"
    Kubectl =     "kubectl"
    Sftp =        "sftp"
    Wireguard =   "wireguard"

