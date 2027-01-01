#!/usr/bin/env bash
# ==============================================================================
# Script 1: 01-system-health-check.sh
# Purpose : Print a quick Linux system health report (OS, Kernel, Uptime,
#           CPU cores, Memory usage, Disk usage, and top memory processes).
# Usage   : ./01-system-health-check.sh
# ==============================================================================

# Exit on error (-e), error on undefined variables (-u), fail pipelines (-o pipefail)
set -euo pipefail

DISK_WARN_THRESHOLD=80

echo "=========================================="
echo "     LINUX SYSTEM HEALTH CHECK REPORT     "
echo "=========================================="
echo "Generated at : $(date '+%Y-%m-%d %H:%M:%S %Z')"
echo "Hostname     : $(hostname)"
echo "Current User : $(whoami)"
echo ""

# 1. OS & Kernel Information
echo "--- [1] OS & Kernel ---"
if [ -f /etc/os-release ]; then
  # Source /etc/os-release in a subshell to read PRETTY_NAME cleanly
  OS_NAME=$(. /etc/os-release && echo "${PRETTY_NAME:-Unknown}")
else
  OS_NAME="Unknown Linux"
fi
echo "OS           : $OS_NAME"
echo "Kernel       : $(uname -r) ($(uname -m))"
echo "Uptime/Load  : $(uptime -p) |$(uptime | awk -F'load average:' '{print $2}')"
echo ""

# 2. CPU & Memory Information
echo "--- [2] CPU & Memory ---"
CPU_CORES=$(nproc)
echo "CPU Cores    : $CPU_CORES"
free -h

MEM_USED_PCT=$(free -m | awk '/^Mem:/ {printf "%.1f", ($3/$2)*100}')
echo "Memory Used  : ${MEM_USED_PCT}%"
echo ""

# 3. Disk Usage Check with Threshold Warning
echo "--- [3] Disk Usage (/) ---"
df -h /
ROOT_DISK_PCT=$(df -P / | awk 'NR==2 {gsub(/%/,"",$5); print $5}')

if [ "$ROOT_DISK_PCT" -ge "$DISK_WARN_THRESHOLD" ]; then
  echo "[WARNING] Root filesystem is at ${ROOT_DISK_PCT}% (>= ${DISK_WARN_THRESHOLD}%)!"
else
  echo "[OK] Root filesystem usage is healthy (${ROOT_DISK_PCT}%)."
fi
echo ""

# 4. Top 5 Memory-Consuming Processes
echo "--- [4] Top 5 Processes by Memory ---"
ps -eo pid,comm,%mem,%cpu --sort=-%mem | head -n 6
echo "=========================================="
