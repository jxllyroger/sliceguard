#!/bin/bash
set -e

if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    echo "Usage: sudo ./uninstall.sh [--reset-limits]"
    echo "Removes user-limit, user-status, panel-cgroup-sync, and /etc/user-limit.conf."
    echo "Pass --reset-limits to also clear the slice caps set by user-limit."
    exit 0
fi

[[ $EUID -ne 0 ]] && echo "Error: Run as root (sudo ./uninstall.sh)" && exit 1

RESET_LIMITS=false
[[ "$1" == "--reset-limits" ]] && RESET_LIMITS=true

# 1. Stop and remove panel sync timer/service if present
if systemctl list-unit-files | grep -q panel-cgroup-sync.timer; then
    systemctl disable --now panel-cgroup-sync.timer 2>/dev/null || true
fi
rm -f /etc/systemd/system/panel-cgroup-sync.service
rm -f /etc/systemd/system/panel-cgroup-sync.timer
systemctl daemon-reload

# 2. Remove CLI binaries and config
rm -f /usr/local/bin/user-limit
rm -f /usr/local/bin/user-status
rm -f /usr/local/bin/panel-cgroup-sync
rm -f /etc/user-limit.conf

echo "Removed user-limit binaries, timer, and config."

# 3. Optional: Clear persistent systemd slice resource caps
if [[ "$RESET_LIMITS" == true ]]; then
    STATE=/var/lib/sliceguard/slices
    if [[ -f "$STATE" ]]; then
        while IFS= read -r SLICE_NAME; do
            [[ "$SLICE_NAME" =~ ^user-[0-9]+\.slice$ ]] || continue
            systemctl revert "$SLICE_NAME" 2>/dev/null || true
        done < "$STATE"
        rm -f "$STATE"
    else
        echo "No record of managed slices; nothing reset."
    fi
    systemctl daemon-reload
    echo "Finished resetting SliceGuard slice limits."
fi
