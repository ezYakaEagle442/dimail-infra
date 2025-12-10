# Debian 12 (Bookworm) Template Builder

Build Debian 12 templates locally using QEMU, then upload to vSphere.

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

# VMware OVF Tool (for vApp property injection)
# Download from https://developer.vmware.com/web/tool/ovf
# Extract to "VMware OVF Tool/" or add to your $PATH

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
template_name = "debian-12-template"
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
- Download Debian 12 ISO
- Create a VM using QEMU
- Install Debian automatically via preseed
- Install cloud-init and VMware tools
- Convert the image to VMDK format

**Build time:**
- With KVM acceleration: 15-25 minutes
- With TCG emulation: 30-60 minutes

The VMDK will be created in `output-debian-12/debian-12-template.vmdk`

### Step 4: Inject vApp Properties for Cloud-Init

To enable vApp properties (`user-data`, `meta-data`, `hostname`) for cloud-init in vSphere, follow these steps after building your VMDK:

1. **Create a minimal VMX file (if not present):**
   ```bash
   cat > output-debian-12/debian-12-template.vmx <<EOF
   .encoding = "UTF-8"
   config.version = "8"
   virtualHW.version = "14"
   guestOS = "debian10-64"
   displayName = "debian-12-template"
   memsize = "2048"
   numvcpus = "2"
   scsi0.present = "TRUE"
   scsi0.virtualDev = "lsilogic"
   scsi0:0.present = "TRUE"
   scsi0:0.fileName = "debian-12-template.vmdk"
   ethernet0.present = "TRUE"
   ethernet0.virtualDev = "vmxnet3"
   ethernet0.networkName = "VM Network"
   ethernet0.addressType = "generated"
   EOF
   ```

2. **Convert to OVF using OVF Tool:**
   ```bash
   ./VMware\ OVF\ Tool/ovftool output-debian-12/debian-12-template.vmx output-debian-12/debian-12-template.ovf
   ```

3. **Inject vApp properties:**
   ```bash
   ./VMware\ OVF\ Tool/add-vapp-properties.sh output-debian-12/debian-12-template.ovf
   ```
   The script will insert a `<ProductSection>` with `user-data`, `meta-data`, and `hostname` properties for cloud-init.

4. **(Optional) Convert to OVA:**
   ```bash
   ./VMware\ OVF\ Tool/ovftool output-debian-12/debian-12-template.ovf output-debian-12/debian-12-template.ova
   ```

### Step 5: Upload to vSphere
```bash
chmod +x upload-to-vsphere.sh
./upload-to-vsphere.sh
```

This will:
- Read configuration from `packer.pkrvars.hcl`
- Upload VMDK/OVA to vSphere datastore
- Create VM from VMDK/OVA
- Convert VM to template

## Build on Different Platforms

### macOS ARM (Apple Silicon)
Default headless:
```bash
./build.sh debian_12
```

Show QEMU window:
```bash
./build.sh debian_12 -var headless=false -var display=cocoa
```

VNC display:
```bash
./build.sh debian_12 -var headless=false -var display=vnc
```

### Logging
```bash
PACKER_LOG=1 ./build.sh debian_12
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
- Debian 12 (Bookworm) - Stable release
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

### vApp properties missing in vSphere
- Ensure you run the OVF Tool and property injection steps above
- Import the OVF/OVA file into vSphere, not just the VMDK

## Notes

- Default accelerator is TCG (works everywhere but slower)
- Use KVM/HVF for better performance when available
- Template is network-agnostic (configured at deployment time)
- Default credentials: `debian` / `packer` (will be changed by cloud-init)
- Debian 12 is the current stable release

## Files

- `debian-12.pkr.hcl` - Main Packer configuration
- `variables.pkr.hcl` - Variable declarations
- `packer.pkrvars.hcl` - Your variable values (not in git)
- `upload-to-vsphere.sh` - Upload script
- `http/preseed.cfg` - Debian automated installation
- `files/cloud-init-config.yaml` - Cloud-init configuration
- `add-vapp-properties.sh` - Script to inject vApp properties into OVF (see VMware OVF Tool directory)

# Debian 12 Packer Template for vSphere

## Usage

1. **Copy and edit the example vars:**
   ```sh
   cp debian_12.example packer.pkrvars.hcl
   # Edit packer.pkrvars.hcl to match your environment
   ```

2. **Build the image:**
   ```sh
   packer build -var-file=packer.pkrvars.hcl debian-12.pkr.hcl
   ```

3. **Inject vApp properties and OVF ISO transport:**
   ```sh
   ./add-vapp-properties.sh output-debian-12/debian-12-template.ovf
   ```

4. **Upload to vSphere:**
   ```sh
   ./upload-to-vsphere.sh
   ```

## Notes

- The template supports both Debian and Ubuntu. Set `os_type` in your Terraform variables to select the correct cloud-init template.
- The OVF will be patched to include vApp properties and OVF ISO transport for cloud-init compatibility.
- The template is ready for use with Terraform and cloud-init.

## File Structure

- `debian-12.pkr.hcl` - Main Packer build file
- `packer.pkrvars.hcl` - Your build variables (copy from example)
- `add-vapp-properties.sh` - Script to patch OVF for vApp/cloud-init
- `upload-to-vsphere.sh` - Script to upload the template to vSphere
- `files/` - Extra config files for cloud-init
- `http/` - Preseed files for automated install
- `scripts/` - Helper scripts for cleanup and update

## Troubleshooting

- If cloud-init does not pick up vApp properties, ensure the OVF transport is set to ISO and vApp properties are present in vSphere.
- For network issues, check that the correct template is used for your OS (`cloudinit_debian_networkd.tpl` for Debian, `cloudinit_ubuntu_netplan.tpl` for Ubuntu).