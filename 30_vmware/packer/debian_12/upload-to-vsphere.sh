#!/usr/bin/env bash
set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
info(){ echo -e "${GREEN}[INFO]${NC} $*"; }
warn(){ echo -e "${YELLOW}[WARN]${NC} $*"; }
err(){ echo -e "${RED}[ERROR]${NC} $*"; exit 1; }
header(){ echo -e "${BLUE}================================================${NC}\n${BLUE}$*${NC}\n${BLUE}================================================${NC}"; }

# Load vars from packer.pkrvars.hcl
if [ -f "packer.pkrvars.hcl" ]; then
  while IFS='=' read -r k v; do
    [[ "$k" =~ ^# || -z "$k" ]] && continue
    k=$(echo "$k" | xargs); v=$(echo "$v" | xargs)
    v="${v%\"}"; v="${v#\"}"
    export "$k"="$v"
  done < packer.pkrvars.hcl
fi

# Map vsphere_* -> vcenter_*
: "${vcenter_server:=${vsphere_server:-}}"
: "${vcenter_username:=${vsphere_user:-}}"
: "${vcenter_password:=${vsphere_password:-}}"
: "${vcenter_datacenter:=${datacenter:-}}"
: "${vcenter_datastore:=${datastore:-}}"
: "${vcenter_folder:=${folder:-Templates}}"
: "${vcenter_resource_pool:=${resource_pool:-}}"
: "${vcenter_network:=${network:-}}"

TEMPLATE_NAME="${template_name:=debian-12-template}"
OUTPUT_DIR="${output_directory:=output-debian-12}"
OVF_FILE="debian-12-template.ovf"
VMDK_FILE="debian-12-template-disk1.vmdk"
MF_FILE="debian-12-template.mf"
VMX_FILE="debian-12-template.vmx"

# Validate
[ -n "$vcenter_server" ] || err "vcenter_server missing"
[ -n "$vcenter_username" ] || err "vcenter_username missing"
[ -n "$vcenter_password" ] || err "vcenter_password missing"
[ -n "$vcenter_datacenter" ] || err "vcenter_datacenter missing"
[ -n "$vcenter_datastore" ] || err "vcenter_datastore missing"
[ -n "$vcenter_resource_pool" ] || err "vcenter_resource_pool missing"
[ -f "$OUTPUT_DIR/$OVF_FILE" ] || err "OVF not found: $OUTPUT_DIR/$OVF_FILE"
[ -f "$OUTPUT_DIR/$VMDK_FILE" ] || err "VMDK not found: $OUTPUT_DIR/$VMDK_FILE"
[ -f "$OUTPUT_DIR/$MF_FILE" ] || warn "Manifest file not found: $OUTPUT_DIR/$MF_FILE (continuing)"
[ -f "$OUTPUT_DIR/$VMX_FILE" ] || warn "VMX file not found: $OUTPUT_DIR/$VMX_FILE (continuing)"
command -v govc >/dev/null 2>&1 || err "govc not installed (brew install govc)"

# govc env
export GOVC_URL="https://$vcenter_server"
export GOVC_USERNAME="$vcenter_username"
export GOVC_PASSWORD="$vcenter_password"
export GOVC_DATACENTER="$vcenter_datacenter"
export GOVC_DATASTORE="$vcenter_datastore"
export GOVC_NETWORK="$vcenter_network"
export GOVC_INSECURE=1

header "Uploading OVF Template to vSphere"

info "Importing OVF as template..."
echo $TEMPLATE_NAME
echo $vcenter_folder
govc import.ovf \
  -name="$TEMPLATE_NAME" \
  -folder="$vcenter_folder" \
  -pool="$vcenter_resource_pool" \
  "$OUTPUT_DIR/$OVF_FILE"
echo je suis mort avant
info "Locating imported VM..."
RAW_VM_PATH=$(govc find -type m -name "$TEMPLATE_NAME" | grep "$vcenter_folder" | head -n1 || true)
if [ -z "$RAW_VM_PATH" ]; then
  warn "Imported VM not found in folder '$vcenter_folder', trying any location..."
  RAW_VM_PATH=$(govc find -type m -name "$TEMPLATE_NAME" | head -n1 || true)
fi
if [ -z "$RAW_VM_PATH" ]; then
  err "Imported VM not found!"
fi

# Compose full VM path for govc commands
VM_PATH="/$vcenter_datacenter${RAW_VM_PATH#.}"
info "Using VM path: $VM_PATH"

info "Marking VM as template..."
if ! govc vm.markastemplate "$VM_PATH"; then
  warn "govc: The operation is not supported on the object. This usually means the VM is not powered off or not in a state that can be marked as a template. Please check in vSphere and power off the VM if needed."
fi

header "Done"
info "Template: $TEMPLATE_NAME"
info "Path:     $VM_PATH"
info "Folder:   $vcenter_folder"
info "Datastore:$vcenter_datastore"
info "Pool:     $vcenter_resource_pool"
info "Note: vApp Options are present in the imported template for cloud-init compatibility."
