#!/bin/bash
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <ovf-file>"
  exit 1
fi

OVF="$1"
TMP="${OVF}.tmp"
VAPP_TMP="$(mktemp /tmp/vapp.XXXXXX)"

echo "Step 1: Preparing ProductSection..."
cat > "$VAPP_TMP" <<EOF
    <ProductSection>
      <Info>Cloud-init vApp properties</Info>
      <Property ovf:key="user-data" ovf:type="string" ovf:userConfigurable="true" ovf:value=""/>
      <Property ovf:key="meta-data" ovf:type="string" ovf:userConfigurable="true" ovf:value=""/>
      <Property ovf:key="hostname" ovf:type="string" ovf:userConfigurable="true" ovf:value=""/>
    </ProductSection>
EOF

# Detect OS for sed/awk/ed compatibility
if [[ "$(uname)" == "Darwin" ]]; then
  SED_INPLACE="sed -i ''"
  USE_ED=true
else
  SED_INPLACE="sed -i"
  USE_ED=false
fi

echo "Step 2: Setting SCSI controller to VirtualSCSI..."
# Only replace ResourceSubType for SCSI Controller (ResourceType 6)
awk '
  /<rasd:ResourceType>6<\/rasd:ResourceType>/ {
    getline; sub(/<rasd:ResourceSubType>.*<\/rasd:ResourceSubType>/, "<rasd:ResourceSubType>VirtualSCSI</rasd:ResourceSubType>")
    print prev; print; next
  }
  { prev = $0 }
  1
' "$OVF" > "$OVF.tmp" && mv "$OVF.tmp" "$OVF"

echo "Step 3: Adding ovf:transport=\"iso\" if missing..."
if ! grep -q '<VirtualHardwareSection[^>]*ovf:transport="iso"' "$OVF"; then
  $SED_INPLACE 's/<VirtualHardwareSection>/<VirtualHardwareSection ovf:transport="iso">/' "$OVF" && echo "  ovf:transport=\"iso\" added."
else
  echo "  ovf:transport=\"iso\" already present."
fi

echo "Step 4: Inserting ProductSection before </VirtualSystem>..."
awk -v vapp="$VAPP_TMP" '
  BEGIN {
    while ((getline line < vapp) > 0) {
      section[++n] = line
    }
    close(vapp)
  }
  /<\/VirtualSystem>/ && !x {
    for (i = 1; i <= n; i++) print section[i]
    x = 1
  }
  { print }
' "$OVF" > "$TMP"
mv "$TMP" "$OVF"

rm -f "$VAPP_TMP"

echo "Step 5: Verifying insertion..."
if grep -q "ProductSection" "$OVF"; then
  echo "SUCCESS: vApp properties inserted into $OVF"
else
  echo "FAILURE: vApp properties NOT found in $OVF"
  exit 1
fi