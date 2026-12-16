# SliceGuard (`user-limit`)

A lightweight, zero-dependency alternative to CloudLinux LVE built on native Linux **systemd user slices** and **cgroups (v1 & v2)**. 

Enforces per-user CPU, RAM, process/task, and disk I/O caps across SSH sessions, cron jobs, and PHP workers (`php-fpm` and `lsphp`).

## Features
* **Auto-Detection (`install.sh`):** Automatically detects cgroups v1 vs. cgroups v2, resolves the root block device (`ploop`, `nvme`, `vda`, `sda`), and adapts to **DirectAdmin**, **cPanel/WHM**, or **standalone** Linux setups.
* **Persistent Resource Caps (`user-limit`):** Applies `CPUQuota`, `MemoryMax`/`MemoryLimit`, `TasksMax`, and `IOReadBandwidthMax`/`IOWriteBandwidthMax` directly to `user-<UID>.slice`.
* **Live LVE-Style Dashboard (`user-status`):** Displays active RAM usage, task counts, and CPU limits across all hosting users.
* **Zero Panel Config Edits (`panel-cgroup-sync`):** On DirectAdmin or cPanel servers, runs a lightweight 5-second systemd timer to sweep `php-fpm` and `lsphp` worker PIDs into their respective `user-<UID>.slice` without modifying panel templates or sockets.

---

## Installation

Place all files (`install.sh`, `uninstall.sh`, `user-limit`, `user-status`, `panel-cgroup-sync`) in the same directory and run:

```bash
chmod +x install.sh uninstall.sh user-limit user-status panel-cgroup-sync
sudo ./install.sh
```

---

## Usage

### Set or Update User Limits
```bash
user-limit <username> [CPUQuota] [MemoryLimit] [TasksMax] [IOBandwidth]
```

**Examples:**
```bash
# Apply defaults (100% CPU, 1G RAM, 50 Tasks, 25MB/s Disk I/O)
sudo user-limit alice

# Custom limits (2 CPU cores, 2GB RAM, 80 Tasks, 50MB/s Disk I/O)
sudo user-limit bob 200% 2G 80 50M
```

### View Live Usage & Limits
```bash
user-status
user-status --live
user-status --user alice
```

### Uninstall
```bash
# Remove scripts and systemd timer (keeps existing slice caps)
sudo ./uninstall.sh

# Remove scripts AND clear all slice resource caps
sudo ./uninstall.sh --reset-limits
```

---

## Optional Tenant Hardening
For standalone Linux servers (not running DirectAdmin/cPanel), you can pair `user-limit` with native filesystem and process isolation:
* **Lock down home directories:** `chmod 750 /home/<username>` (and `usermod -aG <username> www-data` so your web server can still serve static files).
* **Hide other users' processes:** `mount -o remount,hidepid=2 /proc` (and add `proc /proc proc defaults,hidepid=2 0 0` to `/etc/fstab`).
