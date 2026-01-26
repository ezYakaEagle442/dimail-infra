#!/usr/bin/env bash
set -euo pipefail

# setup_coredns_ovh.sh
# Minimal, idempotent setup for CoreDNS on a fresh OVH D2-2 (Debian/Ubuntu compatible).
# Usage: sudo ./setup_coredns_ovh.sh [DOMAIN] [NS_NAME] [PUBLIC_IP]
# Example: sudo ./setup_coredns_ovh.sh centraleparissaclay.fr ns1 1.2.3.4

DOMAIN=${1:-centraleparissaclay.fr}
NS_NAME=${2:-ns1}
PUBLIC_IP=${3:-}

is_valid_ip(){
  printf '%s' "$1" | grep -E -q '^([0-9]{1,3}\.){3}[0-9]{1,3}$'
}

if [ -z "$PUBLIC_IP" ]; then
  echo "Detecting public IP..."
  if command -v curl >/dev/null 2>&1; then
    # use plain-text endpoint to avoid HTML responses
    PUBLIC_IP=$(curl -s https://ifconfig.co/ip || true)
  fi
  if [ -z "$PUBLIC_IP" ] || ! is_valid_ip "$PUBLIC_IP"; then
    echo "Could not detect a valid public IPv4 address. Provide it as third argument." >&2
    exit 1
  fi
fi

WORKDIR=/opt/coredns-${DOMAIN}
ZONES_DIR=${WORKDIR}/zones
COREFILE_PATH=${WORKDIR}/Corefile

echo "Domain: $DOMAIN"
echo "NS host to publish: ${NS_NAME}.${DOMAIN} -> ${PUBLIC_IP}"

echo "Preparing directories under $WORKDIR"
mkdir -p "$ZONES_DIR"
chown root:root "$WORKDIR"
chmod 755 "$WORKDIR"

# Install Docker if missing (apt-based)
install_docker(){
  if command -v docker >/dev/null 2>&1; then
    echo "Docker already installed"
    return
  fi
  echo "Installing docker.io (APT)"
  apt-get update
  apt-get install -y docker.io
  systemctl enable --now docker
}

# Minimal firewall open for DNS
open_firewall(){
  if command -v ufw >/dev/null 2>&1; then
    echo "Configuring ufw to allow DNS (53/tcp, 53/udp)"
    ufw allow 53/tcp
    ufw allow 53/udp
  else
    echo "ufw not found — please ensure your cloud/VPS firewall allows TCP/UDP 53"
  fi
}

# Write Corefile and zone files
write_configs(){
  cat > "$COREFILE_PATH" <<EOF
.:53 {
    forward . 8.8.8.8 1.1.1.1
    log
    errors
}

host.${DOMAIN}:53 {
    file /etc/coredns/host.zone
    log
    errors
}

tech.${DOMAIN}:53 {
    file /etc/coredns/tech.zone
    log
    errors
}
EOF

  cat > "${ZONES_DIR}/host.zone" <<EOF
\$TTL 300
@   IN SOA ${NS_NAME}.${DOMAIN}. admin.${DOMAIN}. (
        2026012101 ; serial
        3600
        1800
        604800
        300 )
    IN NS ${NS_NAME}.${DOMAIN}.
@   IN A ${PUBLIC_IP}
${NS_NAME} IN A ${PUBLIC_IP}
EOF

  cat > "${ZONES_DIR}/tech.zone" <<EOF
\$TTL 300
@   IN SOA ${NS_NAME}.${DOMAIN}. admin.${DOMAIN}. (
        2026012101 ; serial
        3600
        1800
        604800
        300 )
    IN NS ${NS_NAME}.${DOMAIN}.
@   IN A ${PUBLIC_IP}
${NS_NAME} IN A ${PUBLIC_IP}
EOF

  chmod 644 "$COREFILE_PATH" "${ZONES_DIR}/"*.zone
}

run_coredns(){
  # Remove old container if exists
  if docker ps -a --format '{{.Names}}' | grep -q '^coredns-${DOMAIN}$'; then
    docker rm -f coredns-${DOMAIN} || true
  fi

  echo "Starting CoreDNS container (host networking)"
  docker run -d --name coredns-${DOMAIN} --net=host --restart unless-stopped \
    -v "$COREFILE_PATH":/Corefile:ro \
    -v "$ZONES_DIR":/etc/coredns:ro \
    coredns/coredns:latest -conf /Corefile
}

main(){
  if [ "$EUID" -ne 0 ]; then
    echo "This script must be run as root (sudo)" >&2
    exit 1
  fi

  install_docker
  open_firewall
  write_configs
  run_coredns

  echo
  echo "CoreDNS running. Verifications:"
  echo "- Check container: docker ps | grep coredns-${DOMAIN}"
  echo "- Query directly: dig @${PUBLIC_IP} host.${DOMAIN} A +noall +answer"
  echo
  echo "Registrar steps (Gandi UI):"
  echo "1) Create host/glue record: ${NS_NAME} -> ${PUBLIC_IP}"
  echo "2) Add NS records at apex to delegate subdomains:"
  echo "   host.${DOMAIN} NS ${NS_NAME}.${DOMAIN}."
  echo "   tech.${DOMAIN} NS ${NS_NAME}.${DOMAIN}."
  echo
  echo "After registrar changes propagate, test from public resolver:"
  echo "  dig NS host.${DOMAIN} @1.1.1.1 +short"
  echo "  dig host.${DOMAIN} @1.1.1.1 +short"
}

main "$@"
