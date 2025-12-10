#!/bin/bash
# filepath: add-vapp-properties.sh

set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <ovf-file>"
  exit 1
fi

OVF="$1"
TMP="${OVF}.tmp"

# Define the ProductSection to insert, after the end after VirtualHardwareSection
read -r -d '' VAPP_SECTION <<'EOF'
    <ProductSection>
      <Info>Cloud-init vApp properties</Info>
      <Property ovf:key="user-data" ovf:type="string" ovf:userConfigurable="true" ovf:value=""/>
      <Property ovf:key="meta-data" ovf:type="string" ovf:userConfigurable="true" ovf:value=""/>
      <Property ovf:key="hostname" ovf:type="string" ovf:userConfigurable="true" ovf:value=""/>
    </ProductSection>
EOF

# Ensure SCSI controller is set to VirtualSCSI
sed -i.bak 's/<rasd:ResourceSubType>.*<\/rasd:ResourceSubType>/<rasd:ResourceSubType>VirtualSCSI<\/rasd:ResourceSubType>/g' "$OVF"

# Add ovf:transport="iso" to VirtualHardwareSection if not present
if ! grep -q '<VirtualHardwareSection[^>]*ovf:transport="iso"' "$OVF"; then
  sed -i '' 's/<VirtualHardwareSection>/<VirtualHardwareSection ovf:transport="iso">/' "$OVF"
fi

# Insert before </VirtualSystem>
awk -v section="$VAPP_SECTION" '
  /<\/VirtualSystem>/ && !x { print section; x=1 }
  { print }
' "$OVF" > "$TMP"

mv "$TMP" "$OVF"

echo "vApp properties inserted into $OVF"
