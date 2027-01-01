#!/usr/bin/env bash
# ==============================================================================
# Script 3: 03-service-install-and-check.sh
# Purpose : Detect Linux package manager (apt vs dnf/yum), install a service
#           package (default: nginx), enable it at boot, start it, and verify
#           status + listening ports.
# Usage   : sudo ./03-service-install-and-check.sh [service_name]
# Example : sudo ./03-service-install-and-check.sh nginx
# ==============================================================================

set -euo pipefail

if [ "$EUID" -ne 0 ]; then
  echo "[ERROR] Please run with sudo: sudo $0 [service_name]"
  exit 1
fi

SERVICE_NAME="${1:-nginx}"

echo "[1/4] Detecting package manager and installing '${SERVICE_NAME}'..."
if command -v apt-get > /dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  apt-get install -y "$SERVICE_NAME"
elif command -v dnf > /dev/null 2>&1; then
  dnf install -y "$SERVICE_NAME"
elif command -v yum > /dev/null 2>&1; then
  yum install -y "$SERVICE_NAME"
else
  echo "[ERROR] Unsupported package manager (expected apt-get, dnf, or yum)."
  exit 1
fi

echo "[2/4] Enabling and starting '${SERVICE_NAME}' via systemd..."
systemctl enable --now "$SERVICE_NAME"

echo "[3/4] Checking service status..."
if systemctl is-active --quiet "$SERVICE_NAME"; then
  echo "[OK] Service '${SERVICE_NAME}' is active and running."
else
  echo "[ERROR] Service '${SERVICE_NAME}' failed to start!"
  journalctl -u "$SERVICE_NAME" -n 20 --no-pager
  exit 1
fi

echo "[4/4] Checking listening network sockets & HTTP response (if web server)..."
ss -tulnp | grep -E "State|${SERVICE_NAME}|:80 " || true

if [ "$SERVICE_NAME" = "nginx" ] && command -v curl > /dev/null 2>&1; then
  echo ""
  echo "HTTP Header Check (http://localhost):"
  curl -sI http://localhost | head -n 5 || true
fi

echo "[DONE] '${SERVICE_NAME}' installation and verification complete."
