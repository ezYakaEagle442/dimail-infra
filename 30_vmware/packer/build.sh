#!/bin/bash

# Universal Packer build script
# Usage: ./build.sh <distro> [packer-options]
# Examples:
#   ./build.sh debian_12
#   ./build.sh ubuntu_22 -var accelerator=kvm -var cpu_type=host
#   ./build.sh debian_13 -var headless=false -var display=cocoa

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
if [ $# -lt 1 ]; then
    echo_error "Usage: $0 <distro> [packer-options]"
    echo ""
    echo "Available distributions:"
    echo "  debian_12  - Debian 12 (Bookworm) - Stable"
    echo "  debian_13  - Debian 13 (Trixie) - Testing"
    echo "  ubuntu_22  - Ubuntu 22.04 LTS"
    echo "  ubuntu_24  - Ubuntu 24.04 LTS"
    echo ""
    echo "Examples:"
    echo "  $0 debian_12"
    echo "  $0 ubuntu_22 -var accelerator=kvm -var cpu_type=host"
    echo "  $0 debian_13 -var headless=false -var display=cocoa"
    exit 1
fi

DISTRO=$1
shift  # Remove first argument, rest are packer options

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

# Check if packer.pkrvars.hcl exists
if [ ! -f "${DISTRO_DIR}/packer.pkrvars.hcl" ]; then
    echo_error "Configuration file not found: ${DISTRO_DIR}/packer.pkrvars.hcl"
    echo "Please copy packer.pkrvars.hcl.example to packer.pkrvars.hcl and configure it"
fi

# Check for Packer
if ! command -v packer &> /dev/null; then
    echo_error "Packer not found. Please install it first:"
    echo "  macOS: brew install packer"
    echo "  Linux: https://www.packer.io/downloads"
fi

# Check for QEMU
if ! command -v qemu-system-x86_64 &> /dev/null; then
    echo_error "QEMU not found. Please install it first:"
    echo "  macOS: brew install qemu"
    echo "  Linux: sudo apt-get install qemu-system-x86 qemu-utils"
fi

echo_header "Building ${DISTRO} template"
echo_info "Distribution: ${DISTRO}"
echo_info "Working directory: ${DISTRO_DIR}"
echo_info "Additional options: $@"
echo ""

# Change to distro directory
cd "${DISTRO_DIR}"

# Initialize Packer
echo_info "Initializing Packer plugins..."
if ! packer init .; then
    echo_error "Failed to initialize Packer"
fi

# Validate configuration (only with var-file, no custom vars)
echo_info "Validating Packer configuration..."
if ! packer validate -var-file="packer.pkrvars.hcl" .; then
    echo_error "Packer validation failed"
fi

# Build (with all custom vars)
echo_header "Starting build (this may take 15-60 minutes)"
START_TIME=$(date +%s)

if packer build -var-file="packer.pkrvars.hcl" "$@" .; then
    END_TIME=$(date +%s)
    DURATION=$((END_TIME - START_TIME))
    MINUTES=$((DURATION / 60))
    SECONDS=$((DURATION % 60))

    echo ""
    echo_header "Build completed successfully!"
    echo_info "Build time: ${MINUTES}m ${SECONDS}s"
    echo ""

    # Detect output directory and VMDK file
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

    if [ -f "${OUTPUT_DIR}/${VMDK_FILE}" ]; then
        VMDK_SIZE=$(du -h "${OUTPUT_DIR}/${VMDK_FILE}" | cut -f1)
        echo_info "VMDK created: ${OUTPUT_DIR}/${VMDK_FILE} (${VMDK_SIZE})"
    fi

    echo ""
    echo_info "To upload to vSphere, run:"
    echo "  cd $(pwd) && ./upload-to-vsphere.sh"
    echo ""
    echo "Or use the wrapper script:"
    echo "  cd .. && ./upload.sh ${DISTRO}"
else
    echo_error "Build failed"
fi