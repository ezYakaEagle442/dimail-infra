# Run a local development cluster with libvirt
Don't run this setup in production, this is dangerous.
- all certs are self-signed with a public CA root intended for testing
- no network security
- no secrets are secrets

## Standard setup
- 17GiB RAM
- ~20Go disk
- 4 cores minimum 
This can be changed in architecture.tf (see below)

## Installation steps
### Get an architecture template
Clone the repository [dimail-infra-template](https://gitlab.mim-libre.fr/dimail/dimail-infra-template)

### Prepare your computer
#### For Nixos
You need to enable libvirtd and support flakes, you can add these lines to your configuration.nix
```
virtualisation.libvirtd.enable = true;
nix.settings.experimental-features = [ "nix-command" "flakes" ];
```

Run a dev shell to get all necessary tools
```
cd /path/to/dimail-infra/tools/nix
nix develop
```

#### Other linuxes
You need at least:
- open-tofu (tested with 1.9)
- libvirt
- make
- ansible (=2.19)
- cdrkit
- nushell
- python3 & python3-pip & python3-venv

Python dependencies can be installed in a venv
```
python3 -m venv venv
source venv/bin/activate
python3-pip install -r requirements.txt
ansible-galaxy install -r requirements.yml
```

## Prepare some assets
### Generate (or reuse) your ssh key
If you need to generate one:
```
ssh-keygen
```
Copy your public key there: `dimail-infra-template/assets/ssh_keys/your_admin_username`


### Get and resize Debian Cloud image
- Download [debian cloud image](http://cloud.debian.org/images/cloud/bookworm/20250530-2128/debian-12-generic-amd64-20250530-2128.qcow2) in `30_libvirt/debian-bookworm.qcow2`
- Resize the image to 25Go: `qemu-img resize 30_libvirt/debian-bookworm.qcow2 25G`

### Configure libvirt
Adapt the libvirt uri in `30_libvirt/main.tf`
```
provider "libvirt" {
  # Configuration du fournisseur libvirt
  uri = "qemu:///system"
}
```
- You need at least a storage pool named `default`
- Networks are created by opentofu

### Apply the opentofu stack
These steps will create all VMs, networks and needed resources
```
cd /path/to/dimail-infra
source /path/to/dimail-infra-template/.env.libvirt 
make init
make apply
```

> You must be in the dimail-infra root folder when you source `dimail-infra-template/.env.libvirt`
> Given your config, VMs instanciation can take some time, be patient

### Configure your ssh client
Get generated ssh configuration file in `outputs` folder and merge it in your configuration (~/.ssh/config)
You can check connectivity by trying to connect:
```
ssh main.priv.host.libvirt.example.com
```

### Roll ansible install
```
cd 40-ansible
ansible-playbook playbook.yml
```
All the installation steps are executed by ansible at this step.
> Good to know
> - variables and settings are in `dimail-infra-templates/ansible/group_vars/libvirt` and `dimail-infra-templates/ansible/group_vars/mecol`
> - you can execute a partial run with tags (see TAGS.md)
> - it might be a bad idea to run ansible playbook in a wrong order

## Use your new local cluster

### SSH and socks proxy
In order to use local DNS servers providing `example.com` zone, you can use ssh with socks proxy:
```
ssh main.priv.host.libvirt.example.com -D 8888
```

Configure a browser with socks5 proxy (with DNS resolution) on localhost:8888.

### Use API
Clone the repository [dimail-api](https://gitlab.mim-libre.fr/dimail/dimail-api)
```
git clone git@gitlab.mim-libre.fr:dimail/dimail-api.git
```

Install and run nushell, load the client and create your first mailbox. 
```
$ nu
$ cd dimail-api/tools/client_nushell/
$ source .env.libvirt.nu
$ use client.nu
$ client post mailboxes testing.libvirt.example.com example example mailbox "Example Mailbox"
```

> Take a look at the README.md and COOKBOOK.md file in the client directory
> API also comes with a swagger doc: https://api.host.libvirt.example.com/docs

### Connect to webmail with password
In your socks powered browser: https://messagerie.testing.libvirt.example.com and identify yourself with credentials.

### Connect to webmail with OIDC
First, you need to create an identity in the indentity provider
Connect to https://auth.tech.libvirt.example.com/ and get the password in the rauthy container logs (dig with `ssh rauthy@main.priv.host.libvirt.example.com`)
Then create a user with the same email than the user created before.
When created, go to https://messagerie.testing.libvirt.example.com and click on the proconnect button that should go through rauthy identification flow.
