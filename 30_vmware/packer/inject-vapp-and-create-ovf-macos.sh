#!/bin/bash

# Usage: ./inject-vapp-and-create-ovf.sh <distro>
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <distro>"
  exit 1
fi

DISTRO="$1"
DISTRO_DIR="./$DISTRO"
OUTDIR="$DISTRO_DIR/output-${DISTRO//_/-}"
VMX="${OUTDIR}/${DISTRO//_/-}-template.vmx"
OVF="${OUTDIR}/${DISTRO//_/-}-template.ovf"
OVA="${OUTDIR}/${DISTRO//_/-}-template.ova"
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
scsi0:0.fileName = "$(basename "$VMX" .vmx).vmdk"
ethernet0.present = "TRUE"
ethernet0.virtualDev = "vmxnet3"
ethernet0.networkName = "VM Network"
ethernet0.addressType = "generated"
EOF
  echo "Created $VMX"
fi

# Always work from a fresh OVF
if [ -f "$OVF" ]; then
  rm -f "$OVF"
fi

"$OVFTOOL" "$VMX" "$OVF"
echo "Created $OVF"

# 1. Patch SCSI controller
awk '
  BEGIN { in_scsi = 0; replaced = 0 }
  /<Item>/ { in_scsi = 0; replaced = 0 }
  /<rasd:Description>SCSI Controller<\/rasd:Description>/ { in_scsi = 1 }
  in_scsi && /<rasd:ResourceSubType>/ && !replaced {
    print "        <rasd:ResourceSubType>VirtualSCSI</rasd:ResourceSubType>"
    replaced = 1
    next
  }
  !(in_scsi && /<rasd:ResourceSubType>/ && replaced)
  { print }
' "$OVF" > "$TMP" && mv "$TMP" "$OVF"

# 2. Patch ovf:transport
if ! grep -q '<VirtualHardwareSection[^>]*ovf:transport="iso"' "$OVF"; then
  if [ "$(uname)" = "Darwin" ]; then
    sed -i '' 's/<VirtualHardwareSection>/<VirtualHardwareSection ovf:transport="iso">/' "$OVF"
  else
    sed -i 's/<VirtualHardwareSection>/<VirtualHardwareSection ovf:transport="iso">/' "$OVF"
  fi
fi

# 3. Insert ProductSection (only if not present)
if ! grep -q '<ProductSection>' "$OVF"; then
  TMP2="${OVF}.tmp2"
  {
    while IFS= read -r line; do
      if echo "$line" | grep -qE '^[[:space:]]*</VirtualSystem>' ; then
        echo "    <ProductSection>"
        echo "      <Info>Cloud-init vApp properties</Info>"
        echo "      <Property ovf:key=\"user-data\" ovf:type=\"string\" ovf:userConfigurable=\"true\" ovf:value=\"\"/>"
        echo "      <Property ovf:key=\"meta-data\" ovf:type=\"string\" ovf:userConfigurable=\"true\" ovf:value=\"\"/>"
        echo "      <Property ovf:key=\"hostname\" ovf:type=\"string\" ovf:userConfigurable=\"true\" ovf:value=\"\"/>"
        echo "    </ProductSection>"
      fi
      echo "$line"
    done < "$OVF"
  } > "$TMP2"
  mv "$TMP2" "$OVF"
fi

echo "Verifying insertion..."
if grep -q "ProductSection" "$OVF"; then
  echo "SUCCESS: vApp properties inserted into $OVF"
else
  echo "FAILURE: vApp properties NOT found in $OVF"
  exit 1
fi

# --- End vApp and OVF patching ---

# Regenerate manifest after OVF modification and after ovftool has created the disk file
echo "Regenerating manifest..."
(
  cd "$OUTDIR"
  mf_file="$(basename "$OVF" .ovf).mf"
  : > "$mf_file"
  # Parse all disk filenames from OVF (handles both debian12 and debian13)
  for f in "$(basename "$OVF")" $(awk -F'"' '/<File ovf:href=/ {print $2}' "$(basename "$OVF")"); do
    if command -v sha1sum >/dev/null 2>&1; then
      hash=$(sha1sum "$f" | awk '{print $1}')
    else
      hash=$(shasum "$f" | awk '{print $1}')
    fi
    printf "%s  %s\n" "$hash" "$f" >> "$mf_file"
  done
)
echo "Manifest regenerated."

echo "Done: OVF and OVA with vApp properties for $DISTRO"