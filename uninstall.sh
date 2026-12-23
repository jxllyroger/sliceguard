#!/bin/bash
set -e

if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    echo "Usage: sudo ./uninstall.sh [--reset-limits]"
    echo "Removes user-limit, user-status, panel-cgroup-sync, and /etc/user-limit.conf."
    echo "Pass --reset-limits to also clear all custom systemd slice resource caps."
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
    for SLICE_DIR in /etc/systemd/system.control/user-*.slice.d; do
        [[ -d "$SLICE_DIR" ]] || continue
        SLICE_NAME=$(basename "$SLICE_DIR" .d)
        systemctl revert "$SLICE_NAME" 2>/dev/null || true
    done
    rm -rf /etc/systemd/system.control/user-*.slice.d
    systemctl daemon-reload
    echo "Cleared all persistent and active user-<UID>.slice resource limits."
fi
