# Packer Templates for vSphere

Build Linux VM templates locally with QEMU, then upload to vSphere.

## Available Distributions

- **debian_12** - Debian 12 (Bookworm) - Stable
- **debian_13** - Debian 13 (Trixie) - Testing
- **ubuntu_22** - Ubuntu 22.04 LTS (Jammy)
- **ubuntu_24** - Ubuntu 24.04 LTS (Noble)

## Quick Start

### Prerequisites

```bash
# macOS
brew install packer qemu govc

# Linux (Debian/Ubuntu)
sudo apt-get install packer qemu-system-x86 qemu-utils
# Install govc from https://github.com/vmware/govmomi/releases

# Windows WSL2
sudo apt-get install packer qemu-system-x86 qemu-utils
# Install govc from https://github.com/vmware/govmomi/releases
```

**VMware OVF Tool**
- Download from [VMware](https://developer.vmware.com/web/tool/ovf)
- On macOS, extract to `VMware OVF Tool/` in your repo or set the path accordingly.
- On Linux, extract and add to your `$PATH` or reference the binary directly.

### Configuration

Each distribution needs a `packer.pkrvars.hcl` file:

```bash
# Copy example for each distribution
cd debian_12 && cp packer.pkrvars.hcl.example packer.pkrvars.hcl
cd ../debian_13 && cp packer.pkrvars.hcl.example packer.pkrvars.hcl
cd ../ubuntu_22 && cp packer.pkrvars.hcl.example packer.pkrvars.hcl
cd ../ubuntu_24 && cp packer.pkrvars.hcl.example packer.pkrvars.hcl
cd ..
```

Edit each `packer.pkrvars.hcl` with your vSphere settings.

## Build & Upload

### Build a single distribution

```bash
# Default headless build
./build.sh debian_12

# Show QEMU window (macOS GUI)
./build.sh debian_12 -var headless=false -var display=cocoa

# Show QEMU via VNC (all platforms)
./build.sh debian_12 -var headless=false -var display=vnc
```

### Logging

```bash
# Enable verbose Packer logs for a build
PACKER_LOG=1 ./build.sh debian_12
```

### Upload a single distribution

```bash
./upload.sh debian_12
```

### Build all distributions

```bash
./build-all.sh
```

### Upload all distributions

```bash
./upload-all.sh
```

## Platform-Specific Settings

### macOS ARM (Apple Silicon)
Default settings work out of the box:
- Accelerator: TCG (software emulation)
- CPU: max
- Build time: 30-60 minutes per template

### macOS Intel
Use HVF for better performance:
```bash
./build.sh <distro> -var accelerator=hvf -var cpu_type=host
```
- Build time: 15-25 minutes per template

### Linux x86_64
Use KVM for best performance:
```bash
./build.sh <distro> \
  -var accelerator=kvm \
  -var cpu_type=host \
  -var qemu_binary=/usr/bin/qemu-system-x86_64
```
- Build time: 10-20 minutes per template

### Windows WSL2
If nested virtualization is enabled:
```bash
./build.sh <distro> \
  -var accelerator=kvm \
  -var cpu_type=host \
  -var qemu_binary=/usr/bin/qemu-system-x86_64
```

If KVM is unavailable, use TCG (slower):
```bash
./build.sh <distro> \
  -var accelerator=tcg \
  -var cpu_type=max \
  -var qemu_binary=/usr/bin/qemu-system-x86_64
```

### Additional QEMU Options

- `-var display=cocoa` (macOS native window)
- `-var display=gtk` or `-var display=sdl` (Linux GUI)
- `-var headless=false` (show window)
- `-var headless=true` (no window)
- `-var cpu_type=host` (best performance on Linux/Intel)
- `-var cpu_type=max` (default/fallback)

These options are passed to Packer and used in the QEMU builder section of your `.pkr.hcl` files.
You can combine options as needed for your platform and workflow.
See the `build.sh` script for usage examples and available distributions.

## Workflow

1. **Build locally**: Creates VMDK file in `output-<distro>/` directory
2. **Inject vApp properties**: Converts VMDK to OVF/OVA and injects vApp properties for cloud-init (see below)
3. **Upload to vSphere**: Uploads VMDK/OVA and creates template
4. **Use with Terraform**: Deploy VMs from the template

## Directory Structure

```
packer/
├── build.sh              # Build single distribution
├── upload.sh             # Upload single distribution
├── build-all.sh          # Build all distributions
├── upload-all.sh         # Upload all distributions
├── README.md             # This file
├── debian_12/            # Debian 12 configuration
├── debian_13/            # Debian 13 configuration
├── ubuntu_22/            # Ubuntu 22.04 configuration
└── ubuntu_24/            # Ubuntu 24.04 configuration
```

## Features

- Local QEMU build (no vSphere network required)
- Automated installation (preseed/autoinstall)
- Cloud-init configured for vSphere
- VMware Tools pre-installed
- Multi-platform support (macOS/Linux/WSL2)
- Hardware acceleration when available
- Clean templates (no DHCP leases, no history)

## vApp Property Injection for Cloud-Init Templates

To enable vApp properties (`user-data`, `meta-data`, `hostname`) for cloud-init in vSphere, follow these steps after building your VMDK:

1. **Create a minimal VMX file (if not present):**
   ```bash
   cat > output-<distro>/<distro>-template.vmx <<EOF
   .encoding = "UTF-8"
   config.version = "8"
   virtualHW.version = "14"
   guestOS = "debian10-64"
   displayName = "<distro>-template"
   memsize = "2048"
   numvcpus = "2"
   scsi0.present = "TRUE"
   scsi0.virtualDev = "lsilogic"
   scsi0:0.present = "TRUE"
   scsi0:0.fileName = "<distro>-template.vmdk"
   ethernet0.present = "TRUE"
   ethernet0.virtualDev = "vmxnet3"
   ethernet0.networkName = "VM Network"
   ethernet0.addressType = "generated"
   EOF
   ```

2. **Convert to OVF using OVF Tool:**
   ```bash
   ./VMware\ OVF\ Tool/ovftool output-<distro>/<distro>-template.vmx output-<distro>/<distro>-template.ovf
   ```

3. **Inject vApp properties:**
   ```bash
   ./VMware\ OVF\ Tool/add-vapp-properties.sh output-<distro>/<distro>-template.ovf
   ```
   The script will insert a `<ProductSection>` with `user-data`, `meta-data`, and `hostname` properties for cloud-init.

4. **(Optional) Convert to OVA:**
   ```bash
   ./VMware\ OVF\ Tool/ovftool output-<distro>/<distro>-template.ovf output-<distro>/<distro>-template.ova
   ```

5. **Import into vSphere:**
   - Use the vSphere GUI or:
     ```bash
     govc import.ova -name="<distro>-template" -folder="SANDBOX" output-<distro>/<distro>-template.ova
     ```

### Notes

- The vApp properties will appear as editable fields in the vSphere UI when deploying a VM from the template.
- You can customize the `add-vapp-properties.sh` script to add more or different properties as needed.
- The process is identical on macOS and Linux; just ensure you use the correct QEMU and OVF Tool binaries for your platform.

## Troubleshooting

- Use appropriate accelerator per platform
- Slow build: use KVM/HVF, increase CPU/memory
- Upload fails: check vSphere creds/network, govc install, datastore space
- VMDK not found: build first with `./build.sh <distro>`
- vApp properties missing: ensure you run the OVF Tool and property injection steps above

## Support

For detailed docs:
- [Debian 12 README](debian_12/README.md)
- [Debian 13 README](debian_13/README.md)
- [Ubuntu 22.04 README](ubuntu_22/README.md)
- [Ubuntu 24.04 README](ubuntu_24/README.md)