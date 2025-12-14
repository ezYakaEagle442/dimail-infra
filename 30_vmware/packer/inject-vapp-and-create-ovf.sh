#!/bin/sh
set -eu

if [ $# -ne 1 ]; then
  echo "Usage: $0 <distro>"
  exit 1
fi

DISTRO="$1"
DISTRO_DASH=$(echo "$DISTRO" | sed 's/_/-/g')
DISTRO_DIR="./$DISTRO"
OUTDIR="$DISTRO_DIR/output-$DISTRO_DASH"
VMX="$OUTDIR/$DISTRO_DASH-template.vmx"
OVF="$OUTDIR/$DISTRO_DASH-template.ovf"
OVFTOOL="./VMware OVF Tool/ovftool"

# Create minimal VMX if missing
if [ ! -f "$VMX" ]; then
  cat > "$VMX" <<EOF
.encoding = "UTF-8"
config.version = "8"
virtualHW.version = "14"
guestOS = "debian10-64"
displayName = "$DISTRO_DASH-template"
memsize = "2048"
numvcpus = "2"
scsi0.present = "TRUE"
scsi0.virtualDev = "lsilogic"
scsi0:0.present = "TRUE"
scsi0:0.fileName = "$DISTRO_DASH-template.vmdk"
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

# Abort if OVF is already patched or corrupted (should never happen if above is followed)
if grep -q '<ProductSection>' "$OVF" 2>/dev/null; then
  echo "ERROR: OVF already patched or corrupted. Please delete and regenerate from VMX."
  exit 1
fi

TMP="${OVF}.tmp"

# Patch SCSI controller
awk '
  BEGIN { in_item=0; is_scsi=0 }
  /<Item>/ { in_item=1; is_scsi=0 }
  /<rasd:Description>SCSI Controller<\/rasd:Description>/ { if (in_item) is_scsi=1 }
  /<rasd:ResourceSubType>/ && in_item && is_scsi {
    print "        <rasd:ResourceSubType>VirtualSCSI</rasd:ResourceSubType>"
    next
  }
  /<\/Item>/ { in_item=0; is_scsi=0 }
  { print }
' "$OVF" > "$TMP" && mv "$TMP" "$OVF"

# Patch ovf:transport
if ! grep -q '<VirtualHardwareSection[^>]*ovf:transport="iso"' "$OVF"; then
  if [ "$(uname)" = "Darwin" ]; then
    sed -i '' 's/<VirtualHardwareSection>/<VirtualHardwareSection ovf:transport="iso">/' "$OVF"
  else
    sed -i 's/<VirtualHardwareSection>/<VirtualHardwareSection ovf:transport="iso">/' "$OVF"
  fi
fi

# Insert ProductSection (only if not present)
if ! grep -q '<ProductSection>' "$OVF"; then
  TMP2="${OVF}.tmp2"
  TMPIN="${OVF}.tmpin"
  cp "$OVF" "$TMPIN"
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
    done < "$TMPIN"
  } > "$TMP2"
  mv "$TMP2" "$OVF"
  rm -f "$TMPIN"
fi

echo "Verifying insertion..."
if grep -q "ProductSection" "$OVF"; then
  echo "SUCCESS: vApp properties inserted into $OVF"
else
  echo "FAILURE: vApp properties NOT found in $OVF"
  exit 1
fi

echo "Regenerating manifest..."
(
  cd "$OUTDIR"
  mf_file="$(basename "$OVF" .ovf).mf"
  : > "$mf_file"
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

echo "Done: OVF with vApp properties for $DISTRO"