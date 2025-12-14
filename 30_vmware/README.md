# 30_dynamic_vmware

Dynamic, modular Terraform code for deploying VMs on VMware vSphere/ESXi.

---

## Features

- Supports both Ubuntu and Debian templates (using a manual network script due to cloud-init limitations)
- Dynamic VM and network configuration via variables and maps
- Cloud-init integration for automated provisioning (SSH keys, users, hostnames, etc.)
- Per-VM sizing, roles, and tagging (ensure tags exist in vSphere or are managed by Terraform)
- Multi-network support (DMZ/frontend, backend, cluster)
- vApp properties for cloud-init

---

## Requirements

- Terraform 0.13+
- vSphere provider
- Template VM with open-vm-tools installed and enabled
- For Debian 12: cloud-init **does not support** native `network:` block; a manual network script is used ([Debian bug #1039812](https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=1039812))
- All tags used in `roles`, `env`, and `"vmware"` must exist in vSphere or be created by Terraform (`tags.tf`)

---

## Directory Structure

```
cloudinit_debian_networkd.tpl      # Cloud-init template for Debian (manual network)
cloudinit_ubuntu_netplan.tpl       # Cloud-init template for Ubuntu (netplan)
common_ssh_keys.tf                 # SSH key management
common_variables.tf                # Shared and input variables
fetch.tf                           # Data sources for vSphere objects
hosts.tf                           # Main VM resource definitions (dynamic)
image.tf                           # VM template/image lookup
metadata.tf                        # Metadata and annotation logic
network.tf                         # Network resource definitions
outputs.tf                         # Useful outputs (VM names, IPs, etc.)
providers.tf                       # vSphere provider configuration
roles.tf                           # (Optional) Role/group logic
tags.tf                            # Tag and category creation for vSphere
terraform.tfvars.example           # Example variable file
README.md                          # This file
```

---

## Usage

1. **Copy and configure variables:**
   ```sh
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars to match your environment and VM definitions
   ```

2. **Initialize Terraform:**
   ```sh
   terraform init
   ```

3. **Plan the deployment:**
   ```sh
   terraform plan
   ```

4. **Apply the deployment:**
   ```sh
   terraform apply
   ```

---

## Variable Structure

- **Global settings:** vSphere credentials, datacenter, cluster, resource pool, datastore, folder, template name, etc.
- **Networks:**
  ```hcl
  networks = {
    frontend = { name = "VM Network", ip_range = "192.168.1.0/24" }
    backend  = { name = "Backend Network", ip_range = "10.0.0.0/24" }
    cluster  = { name = "Cluster Network", ip_range = "172.16.0.0/24" }
  }
  ```
- **SSH keys:**
  ```hcl
  ssh_public_keys = {
    user1 = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC..."
    user2 = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQD..."
  }
  ```
- **VMs:**
  ```hcl
  vms = {
    vm1 = {
      hostname      = "vm1"
      size          = "normal"
      disk_size     = 40
      network       = "frontend"
      private_ip_num = 10
      roles         = ["web"]
      region        = "default"
    }
    # ...
  }
  ```
- **OS type:**
  Set `os_type` to either `"debian"` or `"ubuntu"`.
- **Environment:**
  Set `env` to your environment name (e.g. `"prod"`).

---

## Cloud-init

- Templates for both Debian and Ubuntu are provided.
- SSH keys and hostname are injected automatically.
- Debian 12 uses a manual network script due to [cloud-init bug #1039812](https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=1039812).
- Ubuntu uses native netplan YAML via cloud-init.
- SSH keys are rendered as a properly indented YAML list.

---

## Tagging

- Tags are attached to VMs based on roles, environment, and `"vmware"`.
- All tags must exist in vSphere or be created by Terraform (`tags.tf`).

---

## Outputs

- VM names and IPs are output after apply.
- Extend `outputs.tf` for more details as needed.

---

## Troubleshooting

- **Cloud-init YAML errors:** Ensure SSH keys are rendered as a properly indented YAML list.
- **Terraform timeouts:** For Debian 12, you may need to set `wait_for_guest_net_timeout = 0` and/or increase the `create` timeout in the VM resource.
- **Tag errors:** Make sure all tags exist in vSphere or are managed by Terraform.

---

## References

- [cloud-init documentation](https://cloudinit.readthedocs.io/en/latest/)
- [Terraform vSphere Provider](https://registry.terraform.io/providers/hashicorp/vsphere/latest/docs)
- [Debian cloud-init bug #1039812](https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=1039812)

---

**This folder is designed to be a flexible, production-ready base for VMware vSphere/ESXi automation.**