# Instances roles
Roles are the way functions are distributed on a platform.
They produce an effect on: 
- network filtering
- servers metadata
- ansible inventories

## Roles/Groups
Every role affected to an instance sets an ansible group containing it.
Roles also come with some constraints (configuration etc.)

- **bastion**: ssh bastion instances, listen 0.0.0.0 when no `wireguard` role present in architecture
- **wireguard**: wireguard servers, when present ssh bastions only listen these instances
- **mecol**: every instance of the platform
- **monitor**: mandatory, must contain 1 instance
- **cert_manager**: ssl certificates production
- **cert_user**: ssl certificates use
- **webfront**: front instances, can be multiple (load balancing)
- **sql_master**: a mariadb instance
  - **sql_server_id**: needed for duplicates, usually master is 1
- **backup_sql**: sql duplicates, can duplicate many masters, see `backup_sql_src`
  - **backup_sql_src**: list of <mastername>:<slavesqlid>. For instance ['master1:2', 'master3:5']
    if <mastername> instance doesn't have `sql_master` role, this will throw an error.
- **ox**: ox7 instance, at least one is mandatory at the moment. Mandatory variables:
  - **ox_sql**: which `sql_master` instance should it use 
  - **ox_name**: OX server name (**server** line in **configdb** database)
  - **ox_store**: filestore management, **file**, or **s3**. If you plan to use ox8, **s3** is mandatory.
  - **ox_params**: enum list:
    - **imap** configure instance for IMAP auth
    - **oidc** configure instance for OIDC auth
    - **prov** configure API to use this instance for provisionning
- **smtp**: smtp server for authenticated mail
  - **smtp_sql**: mariadb for `postfix` database.
- **mx**: mx server for unauthenticated mail
  - **smtp_sql**: mariadb for `postfix` database.
- **imap_front**: dovecot that listens for user's connexions.
  - **imap_sql**: mariadb for `dovecot` database
- **imap_store**: dovecot that stores emails (intended to be on private network)
- **mail_filter**: instance will do email filtering (antispam/antivirus) 
- **solr**: install solr for search engine, must not be mixed with ox
- **backup_mail**: do backup for an `imap_store`. Mandatory variables.
  - **backup_mail_src**: list of **imap_store** instances. ['imapstore1', 'imapstore4'] for instance
- **api_server**: install api container
- **kube**: install kubernetes control-plane and primary worker. Mandatory variable:
  - **kube_flavor**: `rke2` ou `k3s`
- **kube_worker**: install kubernetes worker. Mandatory variable:
  - **control_plane**: name of the `kube` instance to join.
- **kubectl**: admin tools for kubernetes will be installed here. Mandatory variables: 
  - **kubes**: list of `kube` instances, example: ["cluster1_kube","cluste2_cp"]

Some management rules:
you can mix almost any roles on any machine, but there are obvious rules:
- **imap_store** and **backup_mail** must be set on different instances
- **sql_master** et **backup_sql** also must be separated
- **smtp** and **mx** might work separated, but this case is not tested on our side.
- **kube** and **kube_worker** must be separated
- **ox** is mandatory, even if you deploy **ox8** because provisionning of the platform relies on it.

You can find example of a minimal platform with 3 instances in `dimail-infra-template/env-libvirt/`

## SQL connections configuration

**smtp_sql**, **imap_sql**, **api_sql** and **ox_sql** configure which server has to be connected
for each service.

Allowed values:
- **master_name**: This will connect in read-write on `master_name` instance
- **master on slave**: Will use slave for read and master for write

## Ansible playbook and roles
All roles are called from `40_ansible/playbook.yml`.
Tags allow to select parts of the playbook you want to run.
Read TAGS.md to learn how to use them.
