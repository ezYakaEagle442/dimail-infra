#!/bin/bash

# Universal vSphere upload script
# Usage: ./upload.sh <distro>
# Examples:
#   ./upload.sh debian_12
#   ./upload.sh ubuntu_22

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

echo_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

echo_error() {
    echo -e "${RED}[ERROR]${NC} $1"
    exit 1
}

echo_header() {
    echo -e "${BLUE}================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================================${NC}"
}

# Check arguments
if [ $# -ne 1 ]; then
    echo_error "Usage: $0 <distro>"
    echo ""
    echo "Available distributions:"
    echo "  debian_12  - Debian 12 (Bookworm) - Stable"
    echo "  debian_13  - Debian 13 (Trixie) - Testing"
    echo "  ubuntu_22  - Ubuntu 22.04 LTS"
    echo "  ubuntu_24  - Ubuntu 24.04 LTS"
    echo ""
    echo "Examples:"
    echo "  $0 debian_12"
    echo "  $0 ubuntu_22"
    exit 1
fi

DISTRO=$1

# Validate distro
VALID_DISTROS=("debian_12" "debian_13" "ubuntu_22" "ubuntu_24")
if [[ ! " ${VALID_DISTROS[@]} " =~ " ${DISTRO} " ]]; then
    echo_error "Invalid distribution: ${DISTRO}"
    echo "Valid distributions: ${VALID_DISTROS[@]}"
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
    ubuntu_22)
        OUTPUT_DIR="output-ubuntu-22"
        VMDK_FILE="ubuntu-22.04-template.vmdk"
        ;;
    ubuntu_24)
        OUTPUT_DIR="output-ubuntu-24"
        VMDK_FILE="ubuntu-24.04-template.vmdk"
        ;;
esac

if [ ! -f "${DISTRO_DIR}/${OUTPUT_DIR}/${VMDK_FILE}" ]; then
    echo_error "VMDK not found: ${DISTRO_DIR}/${OUTPUT_DIR}/${VMDK_FILE}"
    echo "Please build the template first:"
    echo "  ./build.sh ${DISTRO}"
fi

# Check for govc
if ! command -v govc &> /dev/null; then
    echo_warn "govc not found. Installing..."
    if command -v brew &> /dev/null; then
        brew install govc
    else
        echo_error "Please install govc manually: https://github.com/vmware/govmomi/releases"
    fi
fi

echo_header "Uploading ${DISTRO} template to vSphere"
echo_info "Distribution: ${DISTRO}"
echo_info "Working directory: ${DISTRO_DIR}"
echo ""

VMDK_SIZE=$(du -h "${DISTRO_DIR}/${OUTPUT_DIR}/${VMDK_FILE}" | cut -f1)
echo_info "VMDK file: ${OUTPUT_DIR}/${VMDK_FILE} (${VMDK_SIZE})"
echo ""

# Change to distro directory and run upload script
cd "${DISTRO_DIR}"

if ./upload-to-vsphere.sh; then
    echo ""
    echo_header "Upload completed successfully!"
    echo ""
    echo_info "Template is now available in vSphere"
    echo_info "You can use it with Terraform"
else
    echo_error "Upload failed"
fi