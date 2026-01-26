#!/bin/bash

# Upload all built distributions to vSphere
# Usage: ./upload-all.sh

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

DISTROS=("debian_12" "debian_13")
FAILED_UPLOADS=()

echo_header "Uploading all distributions to vSphere"
echo ""

START_TIME=$(date +%s)

for distro in "${DISTROS[@]}"; do
    echo ""
    echo_header "Uploading ${distro}"

    if ./upload.sh "${distro}"; then
        echo_info "${distro} upload successful"
    else
        echo_info "${distro} upload failed"
        FAILED_UPLOADS+=("${distro}")
    fi
done

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))
MINUTES=$((DURATION / 60))
SECONDS=$((DURATION % 60))

echo ""
echo_header "Upload Summary"
echo_info "Total time: ${MINUTES}m ${SECONDS}s"
echo ""

if [ ${#FAILED_UPLOADS[@]} -eq 0 ]; then
    echo_info "All uploads completed successfully!"
    echo_info "All templates are now available in vSphere"
else
    echo_info "Failed uploads: ${FAILED_UPLOADS[@]}"
    exit 1
fi