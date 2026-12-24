#!/bin/bash
set -e

if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    echo "Usage: sudo ./install.sh"
    echo "Auto-detects cgroups v1/v2 and control panel (DirectAdmin, cPanel, or standalone)"
    echo "and installs user-limit, user-status, and panel-cgroup-sync (if needed)."
    exit 0
fi

[[ $EUID -ne 0 ]] && echo "Error: Run as root (sudo ./install.sh)" && exit 1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 1. Detect cgroups v1 vs v2
[[ -f /sys/fs/cgroup/cgroup.controllers ]] && CGROUP_VER="v2" || CGROUP_VER="v1"

# 2. Detect Control Panel
if [[ -d /usr/local/directadmin ]]; then
    PANEL="directadmin"
elif [[ -d /usr/local/cpanel ]]; then
    PANEL="cpanel"
else
    PANEL="standalone"
fi

# Check requirements before changing anything
[[ -d /run/systemd/system ]] || { echo "Error: systemd is not running." >&2; exit 1; }
FILES=(user-limit user-status)
[[ "$PANEL" != "standalone" ]] && FILES+=(panel-cgroup-sync)
for F in "${FILES[@]}"; do
    [[ -f "${SCRIPT_DIR}/${F}" ]] || { echo "Error: missing ${SCRIPT_DIR}/${F}" >&2; exit 1; }
done

# 3. Write config
cat << EOF > /etc/user-limit.conf
CGROUP_VER="$CGROUP_VER"
PANEL="$PANEL"
EOF
chmod 644 /etc/user-limit.conf

# 4. Install CLI tools
install -m 0755 "${SCRIPT_DIR}/user-limit" /usr/local/bin/user-limit
install -m 0755 "${SCRIPT_DIR}/user-status" /usr/local/bin/user-status

echo "Installed user-limit and user-status (Cgroups: $CGROUP_VER | Panel: $PANEL)"

# 5. If DirectAdmin or cPanel, install background PID sync timer for php-fpm & lsphp
if [[ "$PANEL" == "directadmin" || "$PANEL" == "cpanel" ]]; then
    install -m 0755 "${SCRIPT_DIR}/panel-cgroup-sync" /usr/local/bin/panel-cgroup-sync

    cat << 'EOF' > /etc/systemd/system/panel-cgroup-sync.service
[Unit]
Description=Move Panel PHP Workers into User Slices

[Service]
Type=oneshot
ExecStart=/usr/local/bin/panel-cgroup-sync
EOF

    cat << 'EOF' > /etc/systemd/system/panel-cgroup-sync.timer
[Unit]
Description=Run Panel Cgroup Sync every 5 seconds

[Timer]
OnBootSec=10s
OnUnitActiveSec=5s
AccuracySec=1s

[Install]
WantedBy=timers.target
EOF

    systemctl daemon-reload
    systemctl enable --now panel-cgroup-sync.timer
    echo "Enabled panel-cgroup-sync.timer for $PANEL."
fi
