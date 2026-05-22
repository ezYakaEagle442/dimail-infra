# Manual VM Template Build Procedure (Airgapped Site)

Replicates what `build.sh` + `inject-vapp-and-create-ovf.sh` + `upload.sh` do,
without packer, QEMU, or internet access.

Two paths:
- **Path A** — transfer pre-built OVF from the connected site (fastest)
- **Path B** — build manually inside vSphere from a Debian ISO (no artifacts needed)

---

## Path A — Transfer Pre-Built OVF from Connected Site

### On the connected site (run once per distro version)

```bash
# 1. Build and inject
cd packer
./build.sh debian_12          # produces output-debian-12/debian-12-template.vmdk + .vmx
./inject-vapp-and-create-ovf.sh debian_12
# produces: debian_12/output-debian-12/debian-12-template.ovf + .vmdk + .mf
```

### Transfer to airgapped site

Copy the entire `debian_12/output-debian-12/` directory (OVF + VMDK + MF) to
a USB drive or internal file server accessible from the airgapped vCenter.

Files needed:
```
debian-12-template.ovf
debian-12-template-disk1.vmdk
debian-12-template.mf          # optional, govc skips if absent
```

### Import on airgapped vCenter

```bash
export GOVC_URL="https://<vcenter>"
export GOVC_USERNAME="<user>"
export GOVC_PASSWORD="<pass>"
export GOVC_DATACENTER="<dc>"
export GOVC_DATASTORE="<ds>"
export GOVC_INSECURE=1

govc import.ovf \
  -name="debian-12-template" \
  -folder="Templates" \
  -pool="<resource-pool>" \
  output-debian-12/debian-12-template.ovf

# Mark as template
VM=$(govc find -type m -name "debian-12-template" | head -n1)
govc vm.markastemplate "/<datacenter>${VM#.}"
```

---

## Path B — Full Manual Build Inside Airgapped vSphere

### Prerequisites on the build machine

| Tool | Install |
|------|---------|
| VMware OVF Tool | download from VMware, or copy from connected site |
| `govc` | `brew install govc` / `apt install govc` / copy binary |
| `xmlstarlet` or `awk` | standard on Linux; `brew install xmlstarlet` on macOS |
| Debian 12 ISO | download `debian-12-*-amd64-netinst.iso` or copy from connected site |

---

### Step 1 — Create the VM in vSphere

In vSphere Client (or via govc):

```
Guest OS:      Debian GNU/Linux 12 (64-bit)
CPU:           2
Memory:        2048 MB
Disk:          40 GB, thin/eager-zeroed, SCSI (LSI Logic Parallel → change to VMware Paravirtual)
Network:       vmxnet3 adapter, target network
CD/DVD:        ISO from datastore (upload the Debian ISO first)
```

Via govc:
```bash
govc vm.create \
  -g debian10Guest \
  -m 2048 -c 2 \
  -disk 40GB \
  -net "<network>" \
  -net.adapter vmxnet3 \
  -pool "<resource-pool>" \
  -folder "Templates" \
  debian-12-template

govc vm.disk.change -vm debian-12-template -disk.label "Hard disk 1" -type eagerZeroedThick

# Attach ISO
govc vm.change -vm debian-12-template \
  -e "devices.cdrom.iso=<datastore-path>/debian-12-*-amd64-netinst.iso"
```

---

### Step 2 — Install Debian

**Option 2a: Manual interactive install** (simplest on airgapped)

Boot the VM from the ISO, do a text/graphical install with:

| Setting | Value |
|---------|-------|
| Language | French (fr_FR.UTF-8) — or your site locale |
| Keyboard | fr |
| Hostname | `debian` |
| Domain | `local` |
| Root login | disabled |
| User | `debian` / password `packer` (change post-install if needed) |
| Partitioning | Guided, entire disk, all in one partition |
| Mirror | internal mirror if available, else skip |
| Software | Standard system utilities + SSH server |

**Option 2b: Preseed (unattended)** — copy `debian_12/http/preseed.cfg` to a
web server or TFTP server accessible from the VM network. At the GRUB boot menu:

```
<esc>
auto url=http://<server-ip>/preseed.cfg priority=critical locale=fr_FR.UTF-8 \
  console-setup/layoutcode=fr keyboard-configuration/layoutcode=fr \
  netcfg/choose_interface=auto netcfg/get_hostname=debian netcfg/get_domain=local
<enter>
```

---

### Step 3 — Post-Install Package Setup

SSH into the VM (`debian` / `packer`) and run:

```bash
sudo apt-get update
sudo apt-get install -y \
  openssh-server \
  cloud-init \
  open-vm-tools \
  sudo \
  curl \
  wget \
  vim \
  network-manager

sudo systemctl enable ssh
sudo systemctl enable cloud-init
sudo systemctl enable open-vm-tools
```

Note: On a complate airgap, the `apt get install —download-only` command can be used in another Debian 12 server to get the packages and move them over.

---

### Step 4 — Configure Cloud-Init

```bash
# Datasource priority: OVF (vSphere vApp) first, then VMware, then NoCloud
sudo tee /etc/cloud/cloud.cfg.d/99-datasource.cfg <<EOF
datasource_list: [ OVF, VMware, NoCloud ]
EOF

sudo mkdir -p /etc/cloud/cloud.cfg.d/
sudo tee /etc/cloud/cloud.cfg.d/99-packer.cfg <<'EOF'
#cloud-config
datasource_list: [ OVF, VMware, NoCloud ]

datasource:
  VMware:
    allow_raw_data: true
  OVF:
    allow_raw_data: true

disable_root: false
ssh_pwauth: true

system_info:
  default_user:
    name: debian
    lock_passwd: false
    sudo: ["ALL=(ALL) NOPASSWD:ALL"]
    shell: /bin/bash
  paths:
    cloud_dir: /var/lib/cloud/
    templates_dir: /etc/cloud/templates/

manual_cache_clean: true
EOF
```

---

### Step 5 — Sudoers for Template User

```bash
echo 'debian ALL=(ALL) NOPASSWD:ALL' | sudo tee /etc/sudoers.d/packer
sudo chmod 0440 /etc/sudoers.d/packer
```

---

### Step 6 — System Cleanup (mirrors `scripts/cleanup.sh`)

```bash
sudo apt-get clean && sudo apt-get autoclean && sudo apt-get autoremove -y

# SSH host keys — regenerated on first boot from template
sudo rm -f /etc/ssh/ssh_host_*

# Cloud-init state
sudo cloud-init clean --logs --seed 2>/dev/null || true

# DHCP leases
sudo rm -f /var/lib/dhcp/* /var/lib/dhclient/*

# Network persistence
sudo rm -f /etc/netplan/*.yaml
sudo rm -f /etc/udev/rules.d/70-persistent-net.rules

# Logs
sudo truncate -s 0 /var/log/syslog /var/log/auth.log
sudo find /var/log -type f -name "*.log" -exec sudo truncate -s 0 {} \;

# Histories
cat /dev/null > ~/.bash_history
sudo sh -c 'cat /dev/null > /root/.bash_history'

# Temp
sudo rm -rf /tmp/* /var/tmp/*
```

---

### Step 7 — Shut Down the VM

```bash
sudo shutdown -P now
```

Wait for the VM to reach "Powered Off" in vSphere.

---

### Step 8 — Add vApp Properties in vSphere (replaces OVF patching)

This is the key step that `inject-vapp-and-create-ovf.sh` performs via XML surgery.
In vSphere you can do this directly via the GUI:

1. Right-click the VM → **Edit Settings**
2. Go to **vApp Options** tab
3. Enable vApp Options if not enabled
4. Under **Properties**, add:

| Key | Type | User-configurable | Default |
|-----|------|-------------------|---------|
| `user-data` | String | Yes | (empty) |
| `meta-data` | String | Yes | (empty) |
| `hostname` | String | Yes | (empty) |

5. Under **OVF Environment Transport**, select **ISO image**
6. Click OK

**Via govc** (scriptable):
```bash
export GOVC_URL="https://<vcenter>"
export GOVC_USERNAME="<user>"
export GOVC_PASSWORD="<pass>"
export GOVC_DATACENTER="<dc>"
export GOVC_DATASTORE="<ds>"
export GOVC_INSECURE=1

VM="/<datacenter>/vm/Templates/debian-12-template"

# Enable vApp and add properties
govc vm.change -vm "$VM" \
  -e "vAppConfig.property[0].key=0" \
  -e "vAppConfig.property[0].id=user-data" \
  -e "vAppConfig.property[0].type=string" \
  -e "vAppConfig.property[0].userConfigurable=true" \
  -e "vAppConfig.property[0].defaultValue="

govc vm.change -vm "$VM" \
  -e "vAppConfig.property[1].key=1" \
  -e "vAppConfig.property[1].id=meta-data" \
  -e "vAppConfig.property[1].type=string" \
  -e "vAppConfig.property[1].userConfigurable=true" \
  -e "vAppConfig.property[1].defaultValue="

govc vm.change -vm "$VM" \
  -e "vAppConfig.property[2].key=2" \
  -e "vAppConfig.property[2].id=hostname" \
  -e "vAppConfig.property[2].type=string" \
  -e "vAppConfig.property[2].userConfigurable=true" \
  -e "vAppConfig.property[2].defaultValue="
```

> **Note:** `govc` vApp property manipulation uses `govc vapp.change` or the
> `vm.change` API depending on the govc version. Test first in your environment.
> The GUI approach in Step 8 is more reliable for airgapped sites.

---

### Step 9 — Mark as Template

```bash
govc vm.markastemplate "$VM"
```

Or in vSphere Client: right-click VM → **Template** → **Convert to Template**.

---

## Differences vs. the OVF Patching Path

The OVF inject script also patches:
- **SCSI controller** from `lsilogic` to `VirtualSCSI` — done at VM creation time in Step 1
- **`ovf:transport="iso"`** on `VirtualHardwareSection` — equivalent to GUI "ISO image" transport in Step 8

Both are handled by Steps 1 and 8 when building directly in vSphere.

---

## Debian 13 (Trixie)

Same procedure. Substitute:
- `debian_13` / `debian-13-template` everywhere
- Guest OS: `debian10Guest` still works; or use `other5xLinux64Guest` if available
- ISO: `debian-testing-amd64-netinst.iso`

---

## Quick Reference — Tool Versions Required

| Tool | Min version | Notes |
|------|-------------|-------|
| govc | 0.30+ | `govc version` |
| VMware OVF Tool | 4.4+ | only needed for Path A |
| Debian installer | 12.x / 13.x | netinst ISO |
