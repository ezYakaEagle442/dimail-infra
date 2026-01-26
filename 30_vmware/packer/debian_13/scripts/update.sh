#!/bin/bash
set -e

echo "Updating system packages..."

# Hold kernel packages to prevent updates during build
sudo apt-mark hold linux-image-* linux-headers-* 2>/dev/null || true

sudo apt-get update
sudo apt-get install -y cloud-init
sudo apt-get upgrade -y --no-install-recommends
sudo apt-get autoremove -y
sudo apt-get autoclean -y

echo "Installing base packages..."
sudo apt-get install -y --no-install-recommends \
  curl \
  wget \
  vim \
  net-tools \
  htop \
  git \
  openssh-server

# Unhold kernel packages (in case needed later)
sudo apt-mark unhold linux-image-* linux-headers-* 2>/dev/null || true

echo "System update completed"
