# Onboarding guide

Welcome in dimail-infra ! This guide shall help you to configure your environment and understand basics of this project.

## Prerequisites

1. **Git**
2. **OpenTofu**
3. **Python 3** - with pip and venv

## Configure your environment

1. **Cloner this repository**

    ```sh
    git clone <REPOSITORY_URL>
    cd <REPOSITORY_NAME> 
    ```

2. **Clone config repository**
   ```sh
   git clone <CONFIG_REPOSITORY_URL>
   cd <CONFIG_REPOSITORY_NAME>
   ```

> https://gitlab.mim-libre.fr/dimail/dimail-infra-template is a bare config repository with examples.
> A configuration repository is intended to contain all variables and secrets of your project.
> This is a sensitive repository, ask your team to grant you access.

3. **Configure dependencies**

Any linux or macos system should be able to run this
    ```sh
    cd <CONFIG_REPOSITORY_URL>/
    python -m venv .venv
    source .venv/bin/activate
    cd 40_ansible/
    python3 -m pip install -r requirements.txt
    ansible-galaxy install -r requirements.yml

    ```

In case you use nix-shell, a flake containing a working env is provided in /tools/nix:
    ```nix
    cd /tools/nix
    nix develop
    ``` 

## Add your SSH key to config repository
This action will install your credentials on servers, you need someone who's already granted to help you.

1. **Generate ssh key**

    ```sh
    ssh-keygen -t rsa -b 4096  -C "votre_email@example.com"
    ```

    Feel free to adapt you're key parameters (-t rsa -b 4096 above) to follow your security guidelines.

2. **Add your public ssh key to config repository**

    ```sh
    cp ~/.ssh/<your_key>.pub CONFIG_REPOSITORY/assets/ssh_keys/<your_name>
    ```

3. **Ask someone who trusts you to dispatch your key on platforms**
    
    ```
    cd REPOSITORY_NAME/40_ansible/
    ansible-playbook playbook.yml -t ssh_keys --check --diff
    ```

## **Main folders of the project**

### Tofu stacks
- [30_vms](./30_vms/)
- [30_outscale](./30_outscale/)
- [30_scaleway](./30_scaleway/)
- [30_proxmox](./30_proxmox/), WIP
- [30_libvirt](./30_libvirt/), small dev lab stack, not intended for production

### Ansible
- [40_ansible](./40_ansible/)
- [docs](./docs/)
- [tools](./tools/) : Some misc tools for the project.

## Useful commands
- **initialize Terraform**

    ```sh
    make init
    ```

- **apply changes**

    ```sh
    make apply
    ```

- **destroy everything**

    ```sh
    make destroy
    ```

- **run some tests**

    ```sh
    make test
    ```

## Documentation
See README.md
