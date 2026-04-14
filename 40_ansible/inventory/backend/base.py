import abc
import pydantic

from . import enums

class Volume(abc.ABC):
    def __init__(self,
        device: str,
        mount: str,
    ):
        self.device = device
        self.mount = mount


class KubeApp(pydantic.BaseModel):
    app: str
    kube: str
    access: str
    source_cidrs: list[str]
    services: list[str]
    targets: list[str]
    params: str

class Metadata(pydantic.BaseModel):
    model_config = pydantic.ConfigDict(arbitrary_types_allowed=True)

    machine: "Machine"
    roles: list[enums.Role]
    name: str
    is_public: bool
    public_ip: str | None
    private_ip: str
    priv_fqdn: str
    tech_fqdn: str

    sql_server_id: str | None = None
    imap_sql: str | None = None
    smtp_sql: str | None = None
    api_sql: str | None = None
    ox_sql: str | None = None
    ox_name: str | None = None
    ox_store: str | None = None
    kube_flavor: str | None = None
    control_plane: str | None = None

    ox_params: list[str] = []
    backup_sql_src: list[str] = []
    backup_mail_src: list[str] = []
    kubes: list[str] = []
    kube_app_names: list[str] = []

    kube_apps: dict[str, KubeApp] = {}

class Machine(abc.ABC):
    @abc.abstractmethod
    def volumes(self) -> list[Volume]:
        pass

    @abc.abstractmethod
    def metadata(self) -> Metadata:
        pass

    def name(self) -> str:
        return self.metadata().name

    def roles(self) -> list[str]:
        return self.metadata().roles

    def is_public(self) -> bool:
        return self.metadata().is_public

    def public_ip(self) -> str:
        if self.is_public():
            return self.metadata().public_ip
        else:
            return None

    def private_ip(self) -> str:
        return self.metadata().private_ip

Metadata.model_rebuild()

class Backend(abc.ABC):
    def __init__(self):
        pass

    @abc.abstractmethod
    def all_the_machines(self) -> dict[str, Machine]:
        pass


