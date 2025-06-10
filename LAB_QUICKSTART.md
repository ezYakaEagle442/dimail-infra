# Run local dev openXchange cluster
This is intended for development only and should not be used in production:
- all certs are self-signed with pebble ca root cert… Private key is not private at all.
- there's no firewall policies between VMS
- all credentials and secrets are 

## requirements
open-tofu (tested with 1.9)
libvirt
make
ansible (and thus python3)
cdrkit (for image engineering)
nushell (for api usage)

12G of ram and 3 cores are used by VMs.
Unknown disk space is also required (to be evaluated).

## Installation Steps
### Provide your public ssh key
Choose or generate a new ssh key, and link your public key in `30_libvirt/ssh_key.pub`.

### Get debian image cloud
- Download [debian cloud image](http://cloud.debian.org/images/cloud/bookworm/20250530-2128/debian-12-generic-amd64-20250530-2128.qcow2) and place it to 30_libvirt/debian-bookworm.qcow2
- Resize image to 25G: `qemu-img resize 30_libvirt/debian-bookworm.qcow2 25G`

TODO: make init should do this

### Spin up VMs
- Run each step below
**ATTENTION : il faut pour le moment passer par virt-manager pour initialiser une nouvelle VM. Il faut voir comment se passer de cette étape**
```
source 30_libvirt/env
make init
make apply
# VMs are created at this moment
# Wait until all vms spin up
```

### Configure cluster namespace on your host
#### /etc/hosts method
You can add these line in your local /etc/hosts

```
# DIMAIL local development cluster:
192.168.122.10 main main.libvirt.example.com main.priv.libvirt.example.com webmail.testing.libvirt.example.com api.libvirt.example.com
192.168.122.20 backup backup.libvirt.example.com backup.priv.libvirt.example.com
192.168.122.30 monitor monitor.libvirt.example.com monitor.priv.libvirt.example.com
```

#### alternative: /etc/resolv.conf method
Before all your resolvers, add 192.168.122.10 in first position.
You'd better not remove legacy resolver, because if you destroy the local cluster
you might need them :)

### Install everything on VMS
```
cd 40-ansible
ansible-playbook playbook.yml
```

Ansible will install/configure every needed component, when it finishes (hopefully with
no error), local cluster is ready.

## Get access to local cluster namespace
Local cluster works with a fake example.com dns zone hosted by bind9 on each virtual host.
You can use these DNS on your local host or configure /etc/hosts in order to gain access
to this virtual namespace

### Connect to webmail
In you browser: https://webmail.testing.libvirt.example.com
At the moment no client domain has been configured.

### Connect to API
Clone [dimail-api](https://gitlab.mim-libre.fr/dimail/dimail-api) somewhere (let say $DIMAIL_API)
```
git clone git@gitlab.mim-libre.fr:dimail/dimail-api.git
```

Then run nushell and use dimail-api client.nu.
```
nu
source 30_libvirt/api_env.nu
use $DIMAIL_API/tools/client_nushell/client.nu
client post domains testing.libvirt.example.com --delivery virtual --features=["mailbox", "webmail"] --context_name="testing"
client post mailboxes testing.libvirt.example.com example example mailbox "Example Mailbox"
```

Et voilà, you just got a mailbox credential to log in the webmail.
