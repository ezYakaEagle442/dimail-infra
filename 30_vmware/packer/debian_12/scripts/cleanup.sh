#!/bin/bash

echo "Cleaning up system..."

# Clear package cache
sudo apt-get clean
sudo apt-get autoclean
sudo apt-get autoremove -y

# Clear temporary files
sudo rm -rf /tmp/* 2>/dev/null || true
sudo rm -rf /var/tmp/* 2>/dev/null || true

# Clear SSH keys (will be regenerated)
sudo rm -f /etc/ssh/ssh_host_* 2>/dev/null || true

# Clear cloud-init
sudo cloud-init clean --logs --seed 2>/dev/null || true

# Clear shell history (ignore permission errors)
cat /dev/null > ~/.bash_history 2>/dev/null || true
sudo sh -c 'cat /dev/null > /root/.bash_history' 2>/dev/null || true

# Clear DHCP leases
sudo rm -f /var/lib/dhcp/* 2>/dev/null || true
sudo rm -f /var/lib/dhclient/* 2>/dev/null || true

# Clear network configuration
sudo rm -f /etc/netplan/*.yaml 2>/dev/null || true
sudo rm -f /etc/udev/rules.d/70-persistent-net.rules 2>/dev/null || true

# Clear logs
sudo truncate -s 0 /var/log/syslog 2>/dev/null || true
sudo truncate -s 0 /var/log/auth.log 2>/dev/null || true
sudo find /var/log -type f -name "*.log" -exec sudo truncate -s 0 {} \; 2>/dev/null || true

echo "Cleanup completed"
exit 0
