# Packer Templates for vSphere

Build Linux VM templates locally with QEMU, then upload to vSphere.

## Available Distributions

- **debian_12** - Debian 12 (Bookworm) - Stable
- **debian_13** - Debian 13 (Trixie) - Testing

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
- **Place the extracted OVF Tool in the `packer/VMware OVF Tool/` directory** (so the path is `packer/VMware OVF Tool/ovftool`).
- The injection scripts expect the OVF Tool to be in this location.
- On Linux, you may also add it to your `$PATH` or reference the binary directly, but by default the scripts use the bundled path.

### Configuration

Each distribution needs a `packer.pkrvars.hcl` file:

```bash
# Copy example for each distribution
cd debian_12 && cp packer.pkrvars.hcl.example packer.pkrvars.hcl
cd ../debian_13 && cp packer.pkrvars.hcl.example packer.pkrvars.hcl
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
└── debian_13/            # Debian 13 configuration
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

After building your VMDK, use the provided script to generate and patch the OVF with vApp properties.

### Script Locations and Usage

- **Script location:**
  `packer/inject-vapp-and-create-ovf.sh` (portable, POSIX)
  `packer/inject-vapp-and-create-ovf-macos.sh` (macOS-specific, uses bash)

- **Typical usage:**
  From the `packer` directory, run:
  ```bash
  ./inject-vapp-and-create-ovf.sh debian_12
  ```
  or, on macOS:
  ```bash
  ./inject-vapp-and-create-ovf-macos.sh debian_12
  ```

- **Output directory:**
  The script operates on the corresponding distro subdirectory, e.g. `debian_12/output-debian-12/`.

- **Step files:**
  After each major patching step, the script saves a snapshot of the OVF as `stepX.ovf` (e.g. `step4.ovf`) in the output directory.
  This allows you to inspect the OVF at every stage for debugging and validation.

### Steps Performed by the Script

1. **Create minimal VMX** (if missing) in the output directory.
2. **Generate OVF** from the VMX using OVF Tool.
3. **Check for existing ProductSection** (aborts if already present).
4. **Patch SCSI controller** to use `VirtualSCSI`.
5. **Add `ovf:transport="iso"`** to the `<VirtualHardwareSection>`.
6. **Insert ProductSection** for vApp/cloud-init properties.
7. **Verify insertion** of ProductSection.
8. **Regenerate manifest** for the OVF.

After each step, a file like `step4.ovf` is saved in the output directory for debugging and validation.

### Example

```bash
cd packer
./inject-vapp-and-create-ovf.sh debian_12
```

This will produce:
- `debian_12/output-debian-12/step2.ovf` (after OVF generation)
- `debian_12/output-debian-12/step4.ovf` (after SCSI patch)
- `debian_12/output-debian-12/step5.ovf` (after ovf:transport patch)
- `debian_12/output-debian-12/step6.ovf` (after ProductSection insertion)
- ...and so on, up to `step8.ovf`.

**You can inspect these files to debug or verify each patching step.**

The final OVF (e.g. `debian-12-template.ovf`) will be ready for upload to vSphere, with vApp properties for cloud-init.

---

**Note:**
- Use the script from the `packer` directory and pass the distribution name as an argument.
- The macOS-specific script is only needed if you encounter issues with the portable script on macOS.

---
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