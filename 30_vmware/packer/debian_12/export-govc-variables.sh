#!/bin/bash
set -euo pipefail

VARS_FILE="packer.pkrvars.hcl"

while read -r key value; do
  value=$(echo "$value" | tr -d '"')
  case "$key" in
    vsphere_server)
      export GOVC_URL="https://$value"
      ;;
    vsphere_user)
      export GOVC_USERNAME="$value"
      ;;
    vsphere_password)
      export GOVC_PASSWORD="$value"
      ;;
    datacenter)
      export GOVC_DATACENTER="$value"
      ;;
  esac
done < <(awk -F'=' '/vsphere_server|vsphere_user|vsphere_password|datacenter/ {gsub(/ /,"",$1); print $1,$2}' "$VARS_FILE")

export GOVC_INSECURE=1

# Example usage:
# govc find -type n