# 30_vms – Structure and Usage Guide

This document explains the structure and usage of the `30_vms` Terraform codebase for deploying virtual machines and related infrastructure on OVH (OpenStack) cloud.

---

## Directory Structure

```
30_vms/
├── .terraform/                # Terraform local state, providers, and modules (auto-generated)
├── modules/                   # Reusable Terraform modules for networking and IP management
│   ├── floating_ip_with_reverse/
│   └── multi-region_private_network/
├── .terraform.lock.hcl        # Provider dependency lock file
├── *.tf                       # Main Terraform configuration files
├── README.md                  # (Original project README)
├── README.structure.md        # (This file)
```

---

## Main Terraform Files (Detailed)

- **architecture.tf**
  Defines the overall logical structure of your infrastructure, such as VM groups, roles, and their relationships.
  Useful for expressing high-level design, dependencies, and grouping servers by environment, function, or cluster.

- **constants.tf**
  Contains constant values used throughout the configuration, such as region names, default ports, standard tags, or fixed resource names.
  Centralizes rarely changed values and avoids magic numbers/strings.

- **datas.tf**
  Declares data sources to fetch existing resources from the cloud provider, such as images, flavors, networks, SSH keys, or security groups.
  Ensures your code references the correct, up-to-date resources.

- **images.tf**
  Defines or fetches VM images to be used for instance creation.
  May use data sources to look up image IDs by name or filter, or define custom/public images.

- **ips.tf**
  Manages public and private IP assignments for VMs, including allocation of floating/public IPs and their association with VMs or network interfaces.
  May include logic for reverse DNS or IP reservation.

- **moved.tf**
  Tracks resource renames or moves for Terraform state migration using `moved` blocks.
  Prevents resource recreation and preserves state continuity during refactoring.

- **network_backend.tf / network_frontend.tf / private_networks.tf**
  Define network resources and associations:
  - `network_backend.tf`: Backend network definitions (e.g., for internal services).
  - `network_frontend.tf`: Frontend/public network definitions (e.g., for DMZ or public-facing services).
  - `private_networks.tf`: Private network resources, subnets, and routing for secure internal communication.

- **outputs.tf**
  Defines outputs to expose useful information after `terraform apply`, such as public/private IP addresses, VM names, or network IDs.
  Outputs can be used by other modules, scripts, or for documentation.

- **providers.tf**
  Configures the required Terraform providers (OpenStack, OVH, etc.) and their versions, including authentication and region parameters.

- **security_groups.tf / commont_security_groups.tf / common_rules.tf**
  Define security groups and firewall rules for VM access and isolation:
  - `security_groups.tf`: Main security group resources.
  - `commont_security_groups.tf`: Advanced local logic for dynamically generating security group rules based on roles, Kubernetes clusters, or applications.
  - `common_rules.tf`: Shared or reusable firewall rules.

- **servers.tf / common_servers.tf**
  Main VM resource definitions, including compute, network, and metadata:
  - `servers.tf`: Declares VM resources, their network interfaces, disks, and metadata.
  - `common_servers.tf`: Contains shared logic or reusable blocks for VM creation (e.g., for different roles or environments).

- **sizes.tf**
  Defines VM flavors/sizes, mapping or variables for standardizing VM CPU, RAM, and disk sizes to ensure consistency across deployments.

- **ssh_keys.tf / common_ssh_keys.tf**
  Manages SSH key pairs for VM access:
  - `ssh_keys.tf`: Declares SSH keys to be injected into VMs.
  - `common_ssh_keys.tf`: Shared SSH key logic for multiple VMs or environments.

- **variables.tf / common_variables.tf**
  Declares input variables for customization and reuse:
  - `variables.tf`: Main input variables for the deployment.
  - `common_variables.tf`: Shared or default variables used across modules or environments.

- **volumes.tf**
  Manages block storage volumes attached to VMs, declaring persistent disks, their sizes, and attachment to VMs (useful for databases or stateful services).

---

## Modules

- **floating_ip_with_reverse/**
  Module to allocate floating IPs and configure reverse DNS.

- **multi-region_private_network/**
  Module for creating and associating private networks across regions.

---

## .terraform/

- **providers/**
  Downloaded provider plugins (OpenStack, OVH, etc.).
- **modules/**
  Downloaded or local modules used in the configuration.
- **terraform.tfstate**
  Local state file (should not be committed).

---

## Usage

---

## Customization

---

## Notes

---

## References

- [OVH OpenStack documentation](https://docs.ovh.com/gb/en/public-cloud/)
- [Terraform OpenStack Provider](https://registry.terraform.io/providers/terraform-provider-openstack/openstack/latest/docs)