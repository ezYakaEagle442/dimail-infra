# Run openXchange locally
## requirements
open-tofu
libvirt
make
ansible (and thus python3)

## steps
download debian cloud image in 30-libvirt/debian-bookworm.img

```
source 30-libvirt/env
make init
make apply
cd 40-ansible
ansible-playbook playbook.yml
```

Et voilà.
