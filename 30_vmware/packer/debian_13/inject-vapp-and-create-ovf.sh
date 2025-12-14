#!/bin/bash

# Usage: ./inject-vapp-and-create-ovf.sh <distro>
# Example: ./inject-vapp-and-create-ovf.sh debian_12

set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <distro>"
  exit 1
fi

DISTRO="$1"
DISTRO_DIR="./$DISTRO"
OUTDIR="$DISTRO_DIR/output-${DISTRO//_/-}"
VMX="${OUTDIR}/${DISTRO//_/-}-template.vmx"
VMDK="${OUTDIR}/${DISTRO//_/-}-template.vmdk"
OVF="${OUTDIR}/${DISTRO//_/-}-template.ovf"
OVA="${OUTDIR}/${DISTRO//_/-}-template.ova"
VAPP_SCRIPT="${DISTRO_DIR}/add-vapp-properties.sh"
OVFTOOL="./VMware OVF Tool/ovftool"

# Create minimal VMX if missing
if [ ! -f "$VMX" ]; then
  cat > "$VMX" <<EOF
.encoding = "UTF-8"
config.version = "8"
virtualHW.version = "14"
guestOS = "debian10-64"
displayName = "${DISTRO//_/-}-template"
memsize = "2048"
numvcpus = "2"
scsi0.present = "TRUE"
scsi0.virtualDev = "lsilogic"
scsi0:0.present = "TRUE"
scsi0:0.fileName = "$(basename "$VMDK")"
ethernet0.present = "TRUE"
ethernet0.virtualDev = "vmxnet3"
ethernet0.networkName = "VM Network"
ethernet0.addressType = "generated"
EOF
  echo "Created $VMX"
fi

# Convert VMX to OVF
"$OVFTOOL" "$VMX" "$OVF"
echo "Created $OVF"

# Inject vApp properties
chmod +x "$VAPP_SCRIPT"
"$VAPP_SCRIPT" "$OVF"

# (Optional) Convert OVF to OVA
"$OVFTOOL" "$OVF" "$OVA"
echo "Created $OVA"

echo "Done: OVF and OVA with vApp properties for $DISTRO"