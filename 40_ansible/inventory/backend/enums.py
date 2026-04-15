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
    Idp =         "idp"
    ImapFront =   "imap_front"
    ImapStore =   "imap_store"
    Keycloak =    "keycloak"
    Kube =        "kube"
    Kubectl =     "kubectl"
    KubeWorker =  "kube_worker"
    LdapServer =  "ldap_server"
    MailFilter =  "mail_filter"
    Monitor =     "monitor"
    MX =          "mx"
    ObjectStore = "object_store"
    OX =          "ox"
    Sftp =        "sftp"
    Smtp =        "smtp"
    Solr =        "solr"
    SqlMaster =   "sql_master"
    Webfront =    "webfront"
    Wireguard =   "wireguard"

