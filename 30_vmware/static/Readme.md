# vSphere Infrastructure with Terraform

Deploy and manage Open Exchange infrastructure on VMware vSphere using Terraform. Supports multiple VM deployments with cloud-init configuration, network isolation, and automated provisioning.

## Features

- **Multi-VM deployment** - Deploy multiple VMs from templates (Ubuntu/Debian)
- **Cloud-init integration** - Automated VM configuration via vApp properties
- **Network isolation** - DMZ, Front, and Back networks with no uplinks
- **Static IP configuration** - No DHCP dependency
- **Thin-provisioned storage** - Efficient disk usage
- **Host affinity** - Pin VMs to specific ESXi hosts
- **vApp properties** - Dynamic configuration without rebuilding VMs
- **Multiple NIC support** - Up to 3 network interfaces per VM

## Directory Structure

```
30_vmware/
├── README.md                    # This file
├── variables.tf                 # Variable definitions
├── terraform.tfvars.example     # Example configuration
├── terraform.tfvars             # Your configuration (gitignored)
├── fetch.tf                     # Data sources (vSphere objects)
├── target.tf                    # VM resources and network configuration
├── cloudinit.tpl                # Cloud-init template
├── output.tf                    # Output values
├── .gitignore                   # Git ignore rules
└── packer/                      # Packer templates for building VM images
    ├── README.md
    ├── ubuntu_22/
    ├── ubuntu_24/
    ├── debian_12/
    └── debian_13/
```

## Prerequisites

### Required Software

- **Terraform** >= 1.0.0 (check: `terraform version`)
- **vSphere** 6.7+ with appropriate permissions
- **VM Templates** - Built using Packer (see `packer/` directory)

### vSphere Requirements

- vCenter access with appropriate credentials
- Existing datacenter, cluster, datastore, and resource pool
- Network port groups configured:
  - DMZ network (with uplink for internet)
  - Front network (no uplink, VM-to-VM only)
  - Back network (no uplink, VM-to-VM only)
- VM templates built with cloud-init support

### Network Architecture

**Without NSX-T Advanced Licensing:**
- VMs are pinned to the same ESXi host using `host` parameter
- Front and Back networks use vSphere Standard Switches (vSS) with no uplinks
- Network isolation achieved through closed port groups
- DMZ network has uplink for internet access

**Alternative with affinity rules:**
- Use DRS affinity rules instead of host pinning
- Requires DRS enabled on cluster

## Quick Start

### 1. Build VM Templates

First, create VM templates using Packer:

```bash
cd packer/ubuntu_24
cp packer.pkrvars.hcl.example packer.pkrvars.hcl
# Edit packer.pkrvars.hcl with your vSphere details
packer init .
packer build -var-file="packer.pkrvars.hcl" .
```

See [packer/README.md](packer/README.md) for detailed instructions.

### 2. Configure Terraform

```bash
cd ..  # Back to 30_vmware directory
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your configuration
```

### 3. Initialize Terraform

```bash
terraform init
```

### 4. Plan Deployment

```bash
terraform plan
```

### 5. Deploy Infrastructure

```bash
terraform apply
```

## Configuration

### terraform.tfvars Structure

````hcl
# vSphere Connection
vsphere_server      = "vcsa.example.local"
vsphere_user        = "terraform@example.local"
vsphere_password    = "CHANGE_ME"

# vSphere Resources
datacenter          = "DC-NAME"
datastore           = "DATASTORE-NAME"
folder              = "FOLDER/PATH"
cluster             = "CLUSTER-NAME"
resource_pool       = "RESOURCE-POOL-NAME"

# ESXi Host (for VM pinning)
esxi_host           = "esxi01.example.local"

# Networks
network_name        = "PORTGROUP-DMZ"

# VM Template
ubuntu_name         = "ubuntu-focal-20.04-cloudimg"

# VM Definitions
vms = {
  ox-bastion = {
    hostname           = "ox-bastion"
    ip                 = "198.51.100.140/24"
    ip_v4              = "198.51.100.140"
    netmask_v4         = "255.255.255.0"
    gateway            = "198.51.100.1"
    dns                = "1.1.1.1,8.8.8.8"
    private_ip_1       = "10.0.1.10/24"
    private_ip_1_v4    = "10.0.1.10"
    private_netmask_1_v4 = "255.255.255.0"
    gateway_private_1  = "10.0.1.1"
    private_ip_2       = "10.0.2.10/24"
    private_ip_2_v4    = "10.0.2.10"
    private_netmask_2_v4 = "255.255.255.0"
    gateway_private_2  = "10.0.2.1"
  }
  # ...repeat for other VMs...
}

closed_network_name = "CLOSED NETWORK"
````

### OS Type Selection

Set `os_type` in your `terraform.tfvars` to `"debian"` or `"ubuntu"` to select the correct cloud-init template for your VMs.

### Network Variable Format

For Debian, use split variables for IP and netmask (e.g., `ip_v4`, `netmask_v4`, `private_ip_1_v4`, `private_netmask_1_v4`, etc.).
For Ubuntu, you can use CIDR notation (e.g., `ip = "192.168.1.10/24"`).

### Troubleshooting

- If cloud-init does not configure the VM, ensure vApp properties are present and OVF transport is set to ISO.
- For Debian, verify that `/etc/network/interfaces` is correctly generated.
