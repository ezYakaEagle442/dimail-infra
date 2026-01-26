# Debian 13 (Trixie) Template Builder

Build Debian 13 templates locally using QEMU, then upload to vSphere.

## Why Local Build?

Building locally with QEMU solves the vSphere limitations:
- DHCP works (provided by QEMU)
- Fully automated installation
- No network restrictions
- Test before uploading
- Build on any machine

## Prerequisites

```bash
# macOS
brew install qemu govc

# Linux (Debian/Ubuntu)
sudo apt-get install qemu-system-x86 qemu-utils
# Install govc from https://github.com/vmware/govmomi/releases

# Windows WSL2
sudo apt-get install qemu-system-x86 qemu-utils
# Install govc from https://github.com/vmware/govmomi/releases

# Verify installation
qemu-system-x86_64 --version
govc version
```

## Configuration

1. Copy the example variables file:
```bash
cp packer.pkrvars.hcl.example packer.pkrvars.hcl
```

2. Edit `packer.pkrvars.hcl` with your vSphere credentials:
```hcl
vsphere_server   = "vcsa-67.centralesupelec.fr"
vsphere_user     = "your-username@vsphere.local"
vsphere_password = "your-password"
datacenter       = "DC-CS-VD"
datastore        = "CS-VD-A9K1-SDRS-17"
cluster          = "VD-Cluster00"
resource_pool    = "03-Terraform"
network          = "VD-200-Srv-DMZ"
folder           = "SANDBOX/OX/Templates"

# Template configuration
template_name = "debian-13-template"
vm_cpus       = 2
vm_memory     = 4096
```

## Build Process

### Step 1: Initialize Packer
```bash
packer init .
```

### Step 2: Validate Configuration
```bash
packer validate -var-file="packer.pkrvars.hcl" .
```

### Step 3: Build VMDK Locally
```bash
packer build -var-file="packer.pkrvars.hcl" .
```

This will:
- Download Debian 13 ISO
- Create a VM using QEMU
- Install Debian automatically via preseed
- Install cloud-init and VMware tools
- Convert the image to VMDK format

**Build time:**
- With KVM acceleration: 15-25 minutes
- With TCG emulation: 30-60 minutes

The VMDK will be created in `output-debian-13/debian-13-template.vmdk`

### Step 4: Inject vApp Properties for Cloud-Init

After building your VMDK, run the following from the `packer` directory:

```bash
cd ../packer
./inject-vapp-and-create-ovf.sh debian_13
```

This script will:
- Create a minimal VMX if missing
- Generate an OVF from the VMX
- Patch the OVF for SCSI, ISO transport, and vApp properties
- Save intermediate OVF files as `stepX.ovf` in `debian_13/output-debian-13/` for debugging

The final OVF (`debian-13-template.ovf`) will be ready for upload to vSphere, with vApp properties for cloud-init.

### Step 5: Upload to vSphere
```bash
chmod +x upload-to-vsphere.sh
./upload-to-vsphere.sh
```

This will:
- Read configuration from `packer.pkrvars.hcl`
- Upload VMDK to vSphere datastore
- Create VM from VMDK
- Convert VM to template

## Build on Different Platforms

### macOS ARM (Apple Silicon)
Default configuration works out of the box:
```bash
packer build -var-file="packer.pkrvars.hcl" .
```

Optional: Show GUI window
```bash
packer build -var-file="packer.pkrvars.hcl" \
  -var headless=false \
  -var display=cocoa .
```

### macOS Intel
Use HVF acceleration for better performance:
```bash
packer build -var-file="packer.pkrvars.hcl" \
  -var accelerator=hvf \
  -var cpu_type=host .
```

Optional: Show GUI window
```bash
packer build -var-file="packer.pkrvars.hcl" \
  -var accelerator=hvf \
  -var cpu_type=host \
  -var headless=false \
  -var display=cocoa .
```

### Linux x86_64
Use KVM acceleration (much faster):
```bash
packer build -var-file="packer.pkrvars.hcl" \
  -var accelerator=kvm \
  -var cpu_type=host \
  -var qemu_binary=/usr/bin/qemu-system-x86_64 .
```

### Windows WSL2
If nested virtualization is enabled:
```bash
packer build -var-file="packer.pkrvars.hcl" \
  -var accelerator=kvm \
  -var cpu_type=host \
  -var qemu_binary=/usr/bin/qemu-system-x86_64 .
```

If KVM is unavailable (slower):
```bash
packer build -var-file="packer.pkrvars.hcl" \
  -var accelerator=tcg \
  -var cpu_type=max \
  -var qemu_binary=/usr/bin/qemu-system-x86_64 .
```

## What's Included

The template includes:
- Debian 13 (Trixie) - Testing branch
- Cloud-init configured for vSphere
- VMware Tools (open-vm-tools)
- SSH server enabled
- Sudo configured for automation
- Clean (no DHCP leases, no history)

## Network Configuration

The template is built with DHCP but configured for static IP deployment:
- During build: Uses QEMU's DHCP
- In template: Network config via cloud-init
- At deployment: Static IP via Terraform

## Using with Terraform

```hcl
resource "vsphere_virtual_machine" "debian_vm" {
  name             = "debian-test"
  resource_pool_id = data.vsphere_resource_pool.pool.id
  datastore_id     = data.vsphere_datastore.datastore.id

  num_cpus = 2
  memory   = 4096
  guest_id = "debian12_64Guest"

  clone {
    template_uuid = data.vsphere_virtual_machine.template.id

    customize {
      linux_options {
        host_name = "debian-test"
        domain    = "local"
      }

      network_interface {
        ipv4_address = "138.195.193.150"
        ipv4_netmask = 24
      }

      ipv4_gateway    = "138.195.193.1"
      dns_server_list = ["138.195.194.23", "138.195.194.24"]
    }
  }

  network_interface {
    network_id   = data.vsphere_network.network.id
    adapter_type = "vmxnet3"
  }

  disk {
    label            = "disk0"
    size             = 100
    thin_provisioned = true
  }
}
```

## Troubleshooting

### QEMU window closes immediately
Check the preseed configuration in `http/preseed.cfg`

### SSH timeout
- Increase `ssh_timeout` in the .pkr.hcl file
- TCG emulation is slower than KVM/HVF

### Upload fails
- Verify vSphere credentials in `packer.pkrvars.hcl`
- Check network connectivity to vSphere
- Ensure sufficient datastore space

### Slow build performance
- Use KVM (Linux) or HVF (macOS Intel) instead of TCG
- Increase CPU/memory allocation
- Use SSD for output directory

## Notes

- Debian 13 is currently in testing - Use stable Debian 12 for production
- Default accelerator is TCG (works everywhere but slower)
- Use KVM/HVF for better performance when available
- Template is network-agnostic (configured at deployment time)
- Default credentials: `debian` / `packer` (will be changed by cloud-init)

## Files

- `debian-13.pkr.hcl` - Main Packer configuration
- `variables.pkr.hcl` - Variable declarations
- `packer.pkrvars.hcl` - Your variable values (not in git)
- `upload-to-vsphere.sh` - Upload script
- `http/preseed.cfg` - Debian automated installation
- `files/cloud-init-config.yaml` - Cloud-init configuration

## Build Scripts

Show QEMU window (macOS):
```bash
./build.sh debian_13 -var headless=false -var display=cocoa
```

VNC display:
```bash
./build.sh debian_13 -var headless=false -var display=vnc
```

Logging:
```bash
PACKER_LOG=1 ./build.sh debian_13
```
