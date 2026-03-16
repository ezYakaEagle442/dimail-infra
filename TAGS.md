# Ansible Tags

The main ansible playbook (`40_ansible/playbook.yml`) includes many roles, and
can be (very) long to run in full. This is particularly annoying during the
development/tuning/debugging phases on a special feature, or when you know
exactly which update We want to deploy on a given environment. 

The set of roles used by the main playbook is therefore designed to be driven
by tags (sometimes at different levels) so that only a part of the playbook
can be played.

Here are the different tags, presented in a hierarchical manner. When a tag is
hierarchically presented under another (e.g., **check_env** and **check_vars**
are under **check**) is that there is an implication from one to the other
(so, If you run the playbook on the tag **check** the tasks tagged
**check_env** and **check_vars** will be played).

# Description

The main Ansible playbook (`40_ansible/playbook.yml`) includes many roles and
can take a long time to run in its entirety. This is particularly troublesome
during the development/tuning/debugging phases for a specific feature, or when
you know exactly which update you want to deploy to a given environment.
All of the roles used by the main playbook are therefore designed to be
controlled by tags (sometimes at different levels).
The main playbook is therefore designed to be controlled by tags (sometimes at
different levels).      

All of the roles used by the main playbook are therefore designed to     
be controlled by tags (sometimes at different levels) so that only a      
part of the playbook can be run.                                           
                                                                                
Here are the different tags, presented in hierarchical order. When a tag is  
presented hierarchically under another (for example, **check_env** and
**check_vars** are under **check**), this means that there is an implication
from one to the other (so, if we run the playbook on the **check** tag, the
tasks with the **check_env** and **check_vars** will be played).  

- **check**: verifies that the environment appears to be compliant for
    deploying a platform                                                                
  - **check_env**: verifies the environment                                      
  - **check_vars**: verifies the Ansible variables declared in the inventory   
  - **check_sql**: checks the consistency of roles between **sql_master** and
    **backup_sql** (you cannot be the replica of a master that does not exist;
    if a service uses `master on slave`, then **slave** is indeed a replica of
    **master**, etc.). 
- **vars**: (always played, regardless of the requested tag) dynamically
  constructs certain variables (currently being removed to migrate to Python
  calculations, which are less complex to debug)                                             
- **cert**: does everything necessary to construct/renew the certificates
  deployed by Ansible                                                          
  - **certvars**: calculates variables useful for producing certificates
- **ssh_keys**: deploys authorized SSH keys on machines
- **system**: deploys the basic system configuration
  - **disk**: ensures that all filesystems are formatted and mounted
  - **logs**: sets up the `rsyslog` configuration                        
  - **sticky_users**: when a blank platform is deployed using volumes
    that already contain data, detects and resumes the uids of key users
    (`mysql`, `dovenull`, `api`, etc.) to ensure that services are deployed
    with the correct uids, which Debian cannot guarantee on its own.                      
  - **repo**: installs the various Debian repositories used                    
  - **security**: installs some security elements (`fail2ban`,
    ssh configuration, etc.)
- **fail2ban**: installs and configure fail2ban, with jails
  - for sshd (on every host)
  - for postfix (on hosts having role smtp or mx)
  - for dovecot-pop3imap (on hosts having role imap_front or imap_store)
- **monitor**: installs and configures everything necessary for `nagios` to
  monitor the entire platform                                                   
  - **nagios**: installs and configures `nagios` on the monitoring server    
  - **prometheus**: installs and configures `prometheus`                          
  - **perses**: installs and configures `perses` to generate graphs from the
    data from `prometheus`                                                             
  - **monitorhost**: adds each machine to the `nagios` configuration for the
    common part of monitoring (ping, SSH, etc.)                           
  - **monitorcert**: adds certificate monitoring (validity date) on protocols
    where the certificate in question is used (SMTP, IMAP, HTTP, etc.)            
  - **monitordb**: adds supervision of database servers
  - **monitorox**: adds supervision of `open-xchange` servers
  - **monitorsmtp**: adds supervision of `postfix` servers
  - **monitorimap**: adds supervision of `dovecot` servers               
  - **monitorldap**: adds monitoring of `openldap` servers (deprecated)
- **api**: installs and configures the API server that controls the platform
  - **apidb**: sets up the API server databases              
  - **apivars**: calculates the variables needed to configure the API server
  - **apislave**: installs the scripts that the API server will need to control
    the machines on them                                                     
  - **apiadmin**: creates the first admin in the API to ensure its security
- Messaging services:
  - **ox**: installs and configures `open-xchange` webmail                     
    - **oxinit**: basic installation of OX (packages, initial setup, creation
      of central databases)
    - **oxfront**: installs the front end (on the machine with the **webfront**
      role)
    - **oxplugins**: installs and configures plugins written by DINUM
    - **oxdb**: configures service databases for OX
    - **oxconfig**: updates OX configuration files              
    - **oxadminscripts**: installs open-xchange administration scripts
      (deprecated, replaced by the API)
  - **ox8**: deploys openXchange 8 applications based on the `kube_apps` that
    request them (see `kubectl` in ROLES.md)
  - **amavis**: (deprecated, replaced by the **spam** tag) installs and
    configures `amavis` (anti-virus and anti-spam filtering)
  - **spam**: installs and configures mail filtering tools (`amavis` and
    `spamassassin`) on the machines responsible for mail filtering.                               
  - **smtp**: installs and configures the transport part of the mail system
    (`postfix`).
  - **smtpdb**: sets up the databases used by `postfix`.    
  - **imap**: installs and configures `dovecot`.                                   
    - **imapdb**: sets up the databases used by `dovecot`    
    - **imap_master**: installs the part specific to the main IMAP servers
- **webfront**: installs and configures the web front end for all services
- **mariadb**: installs and configures the `mariadb` server (for its common
  part)
  - **replica**: enables replication between the master server and the slave
    server for the database                                                          
- **keycloak**: installs and configures `keycloak` (only used for certain
  tests)
  - **keycloak_config**: configures `keycloak` (WIP, not working)
- **kube**: Installs the kubernetes clusters (`kube` + `kube_worker` +
  `kubectl`)
  - **kube_controlplane**: Installs `kube` servers
  - **kube_worker**: Installs workers (fails if the corresponding kubes are not
    installed)
  - **kubectl**: Installs kubectl environments on the corresponding machines
    (fails if kubes are not installed)
- **test_data**: (not played by default) creates test accounts on the platform,
  based on the data present in the Ansible variables                              
- **ldap**: (deprecated) installs and configures an LDAP server                  
  - **ldapssl**: (deprecated) configures encryption for connections to the LDAP
    server
- **services**: (always played, regardless of the requested tag) ensures that
  the services are in the desired state (for example, stopped when they have
  been explicitly stopped, even though another job in the playbook may have
  restarted them)  
- **cyberwatch**: installs CyberWatch tools (DINUM specific)                        
  - **run_cyberwatch**: run cyberwatch tools
- **reboot_vm**: (not played by default) reboots all machines. Must be run
  alone, and twice in a row (because of bastion reboots).
- **destroy_nginx**: (not played by default) deletes nginx configurations, must
  be run alone and followed by a full execution of the playbook to rebuild the
  configurations.
- **force_upgrade**: (not played by default) must be run alone, applies all
  upgrades proposed by apt on all machines.
