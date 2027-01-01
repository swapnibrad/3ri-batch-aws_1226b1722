#!/usr/bin/env bash
# ==============================================================================
# Script 2: 02-user-onboarding.sh
# Purpose : Idempotently create a Linux group, onboard a user into that group,
#           and configure a shared workspace directory with proper ownership
#           and SetGID permissions (2770).
# Usage   : sudo ./02-user-onboarding.sh <username> <groupname>
# Example : sudo ./02-user-onboarding.sh intern_ravi intern_devs
# ==============================================================================

set -euo pipefail

# 1. Ensure script is run as root / sudo
if [ "$EUID" -ne 0 ]; then
  echo "[ERROR] Please run this script with sudo: sudo $0 <username> <groupname>"
  exit 1
fi

# 2. Validate CLI arguments
if [ "$#" -ne 2 ]; then
  echo "Usage: sudo $0 <username> <groupname>"
  exit 1
fi

USERNAME="$1"
GROUPNAME="$2"
SHARED_DIR="/opt/projects/${GROUPNAME}"

# 3. Create group if it does not already exist
if getent group "$GROUPNAME" > /dev/null; then
  echo "[INFO] Group '$GROUPNAME' already exists."
else
  groupadd "$GROUPNAME"
  echo "[OK] Created group '$GROUPNAME'."
fi

# 4. Create user with home directory (-m) and bash shell (-s), or update groups
if id "$USERNAME" > /dev/null 2>&1; then
  echo "[INFO] User '$USERNAME' already exists. Ensuring membership in '$GROUPNAME'..."
  usermod -aG "$GROUPNAME" "$USERNAME"
else
  useradd -m -s /bin/bash -G "$GROUPNAME" "$USERNAME"
  echo "[OK] Created user '$USERNAME' and added to group '$GROUPNAME'."
fi

# 5. Create shared project folder with SetGID (2770) so files inherit team group
mkdir -p "$SHARED_DIR"
chown "root:${GROUPNAME}" "$SHARED_DIR"
chmod 2770 "$SHARED_DIR"

echo ""
echo "--- Onboarding Verification ---"
id "$USERNAME"
ls -ld "$SHARED_DIR"
echo "[SUCCESS] User '$USERNAME' onboarded to '$GROUPNAME' with workspace '$SHARED_DIR'."
