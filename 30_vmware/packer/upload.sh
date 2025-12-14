#!/bin/sh

# Universal vSphere upload script (POSIX)
# Usage: ./upload.sh <distro>
# Example:
#   ./upload.sh debian_12

set -e

echo_info() {
    echo "[INFO] $1"
}

echo_warn() {
    echo "[WARN] $1"
}

echo_error() {
    echo "[ERROR] $1"
    exit 1
}

echo_header() {
    echo "================================================"
    echo "$1"
    echo "================================================"
}

# Check arguments
if [ $# -ne 1 ]; then
    echo_error "Usage: $0 <distro>
Available distributions:
  debian_12  - Debian 12 (Bookworm) - Stable
  debian_13  - Debian 13 (Trixie) - Testing

Example:
  $0 debian_12"
fi

DISTRO=$1

# Validate distro
VALID_DISTROS="debian_12 debian_13"
FOUND=0
for d in $VALID_DISTROS; do
    if [ "$d" = "$DISTRO" ]; then
        FOUND=1
        break
    fi
done
if [ "$FOUND" -ne 1 ]; then
    echo_error "Invalid distribution: ${DISTRO}
Valid distributions: $VALID_DISTROS"
fi

DISTRO_DIR="${DISTRO}"

# Check if distro directory exists
if [ ! -d "${DISTRO_DIR}" ]; then
    echo_error "Distribution directory not found: ${DISTRO_DIR}"
fi

# Check if upload script exists
if [ ! -f "${DISTRO_DIR}/upload-to-vsphere.sh" ]; then
    echo_error "Upload script not found: ${DISTRO_DIR}/upload-to-vsphere.sh"
fi

# Check if VMDK exists
case ${DISTRO} in
    debian_12)
        OUTPUT_DIR="output-debian-12"
        VMDK_FILE="debian-12-template.vmdk"
        ;;
    debian_13)
        OUTPUT_DIR="output-debian-13"
        VMDK_FILE="debian-13-template.vmdk"
        ;;
esac

if [ ! -f "${DISTRO_DIR}/${OUTPUT_DIR}/${VMDK_FILE}" ]; then
    echo_error "VMDK not found: ${DISTRO_DIR}/${OUTPUT_DIR}/${VMDK_FILE}
Please build the template first:
  ./build.sh ${DISTRO}"
fi

# Check for govc
if ! command -v govc >/dev/null 2>&1; then
    echo_warn "govc not found. Please install govc manually: https://github.com/vmware/govmomi/releases"
    exit 1
fi

echo_header "Uploading ${DISTRO} template to vSphere"
echo_info "Distribution: ${DISTRO}"
echo_info "Working directory: ${DISTRO_DIR}"
echo ""

VMDK_SIZE=$(du -h "${DISTRO_DIR}/${OUTPUT_DIR}/${VMDK_FILE}" | awk '{print $1}')
echo_info "VMDK file: ${OUTPUT_DIR}/${VMDK_FILE} (${VMDK_SIZE})"
echo ""

# Change to distro directory and run upload script
cd "${DISTRO_DIR}"

if sh ./upload-to-vsphere.sh; then
    echo ""
    echo_header "Upload completed successfully!"
    echo ""
    echo_info "Template is now available in vSphere"
    echo_info "You can use it with Terraform"
else
    echo_error "Upload failed"
fi