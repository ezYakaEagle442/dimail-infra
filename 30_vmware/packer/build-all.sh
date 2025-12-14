#!/bin/bash

# Build all distributions
# Usage: ./build-all.sh [packer-options]
# Examples:
#   ./build-all.sh
#   ./build-all.sh -var accelerator=kvm -var cpu_type=host

set -e

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

echo_header() {
    echo -e "${BLUE}================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================================${NC}"
}

DISTROS=("debian_12" "debian_13" "ubuntu_22" "ubuntu_24")
FAILED_BUILDS=()

echo_header "Building all distributions"
echo_info "This will build: ${DISTROS[@]}"
echo_info "Additional options: $@"
echo ""

START_TIME=$(date +%s)

for distro in "${DISTROS[@]}"; do
    echo ""
    echo_header "Building ${distro}"

    if ./build.sh "${distro}" "$@"; then
        echo_info "${distro} build successful"
    else
        echo_info "${distro} build failed"
        FAILED_BUILDS+=("${distro}")
    fi
done

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))
MINUTES=$((DURATION / 60))
SECONDS=$((DURATION % 60))

echo ""
echo_header "Build Summary"
echo_info "Total time: ${MINUTES}m ${SECONDS}s"
echo ""

if [ ${#FAILED_BUILDS[@]} -eq 0 ]; then
    echo_info "All builds completed successfully!"
    echo ""
    echo_info "To upload all templates to vSphere, run:"
    echo "  ./upload-all.sh"
else
    echo_info "Failed builds: ${FAILED_BUILDS[@]}"
    exit 1
fi