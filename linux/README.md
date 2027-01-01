# Linux Fundamentals & Shell Scripting – Hands-on Guide for Interns

> **Goal:** Build strong Linux essentials for cloud and DevOps roles: OS & hardware inspection, users/groups, file permissions (`chmod`/`chown`), memory & disk checks, package/service installation (`systemctl`), networking diagnostics, and 3 ready-to-run Bash scripts with line-by-line explanations.

---

## Table of Contents

1. [The Big Picture (Why Linux Matters in Cloud/DevOps)](#1-the-big-picture-why-linux-matters-in-clouddevops)
2. [Linux Directory Hierarchy Cheat Sheet](#2-linux-directory-hierarchy-cheat-sheet)
3. [Essential Linux Commands](#3-essential-linux-commands)
   - 3.1 [OS & System Information](#31-os--system-information)
   - 3.2 [Navigation, Files & Text Processing](#32-navigation-files--text-processing)
   - 3.3 [Users & Groups Management](#33-users--groups-management)
   - 3.4 [File Permissions & Ownership](#34-file-permissions--ownership)
   - 3.5 [Memory, CPU & Disk Usage](#35-memory-cpu--disk-usage)
   - 3.6 [Processes & Services (`systemctl` + Package Installation)](#36-processes--services-systemctl--package-installation)
   - 3.7 [Networking & Troubleshooting](#37-networking--troubleshooting)
4. [Included Practice Scripts (3 Scripts with Explanations)](#4-included-practice-scripts-3-scripts-with-explanations)
   - [Script 1 – `01-system-health-check.sh` (OS, CPU, Memory & Disk Report)](#script-1--01-system-health-checksh-os-cpu-memory--disk-report)
   - [Script 2 – `02-user-onboarding.sh` (Automated User, Group & Permission Setup)](#script-2--02-user-onboardingsh-automated-user-group--permission-setup)
   - [Script 3 – `03-service-install-and-check.sh` (Install, Enable & Verify `nginx`)](#script-3--03-service-install-and-checksh-install-enable--verify-nginx)
5. [Hands-on Lab Practices (3 Labs)](#5-hands-on-lab-practices-3-labs)
6. [Common Mistakes & Quick Quiz](#6-common-mistakes--quick-quiz)

---

## 1. The Big Picture (Why Linux Matters in Cloud/DevOps)

Over **90% of cloud workloads** (AWS EC2, Docker containers, Kubernetes nodes, Jenkins runners, and Ansible targets) run on **Linux** (Ubuntu, Amazon Linux, RHEL, Alpine). Mastering basic Linux commands and Bash scripting lets you inspect servers, debug broken services, manage permissions safely, and automate routine operations.

---

## 2. Linux Directory Hierarchy Cheat Sheet

| Directory | Purpose |
|-----------|---------|
| `/` | Root directory (top of the entire filesystem) |
| `/home/<user>` | Personal home directories for regular users (e.g., `/home/ubuntu`) |
| `/root` | Home directory for the `root` superuser |
| `/etc` | System & service configuration files (e.g., `/etc/nginx/nginx.conf`, `/etc/passwd`) |
| `/var/log` | System & application log files (e.g., `/var/log/syslog`, `/var/log/nginx/error.log`) |
| `/tmp` | Temporary files (cleared on reboot) |
| `/usr/local/bin` | Custom binaries / scripts installed for all users |
| `/opt` | Optional / third-party enterprise software packages |

---

## 3. Essential Linux Commands

### 3.1 OS & System Information

| Command | What it does |
|---------|--------------|
| `cat /etc/os-release` | Shows exact Linux distro name and version (Ubuntu 22.04, Amazon Linux 2023, etc.) |
| `uname -a` | Shows kernel version, hostname, and CPU architecture (`x86_64` or `aarch64`) |
| `hostnamectl` | Displays hostname, OS, kernel, and virtualization info |
| `uptime` | Shows how long the server has been running + 1/5/15-min load averages |
| `whoami` / `id` | Shows current username, UID, GID, and group memberships |
| `lscpu` | Displays CPU cores, threads, and processor model |

---

### 3.2 Navigation, Files & Text Processing

| Command | What it does |
|---------|--------------|
| `pwd` / `ls -la` | Print working directory / list all files (including hidden `.` files) with permissions |
| `cd /var/log` | Change directory to `/var/log` |
| `mkdir -p app/logs` | Create nested directories safely without error if they exist |
| `cp -r src/ dest/` | Copy files or directories recursively |
| `mv old.txt new.txt` | Move or rename a file |
| `rm -rf folder/` | Delete directory recursively (use carefully!) |
| `cat file` / `less file` | View entire file / scroll through large files (`q` to quit) |
| `head -n 20` / `tail -f app.log` | View first 20 lines / live-stream new log lines as they arrive |
| `grep -rn "ERROR" /var/log/` | Search recursively for `"ERROR"` with line numbers |
| `find /var/log -name "*.log"` | Find files matching a pattern |

---

### 3.3 Users & Groups Management

*(Note: Most user/group changes require `sudo`.)*

| Command | What it does |
|---------|--------------|
| `sudo useradd -m -s /bin/bash intern1` | Create user `intern1` with a home directory (`/home/intern1`) and Bash shell |
| `sudo passwd intern1` | Set or change password for `intern1` |
| `sudo groupadd devops` | Create a new group called `devops` |
| `sudo usermod -aG devops intern1` | **Append** (`-aG`) `intern1` to the `devops` group *(never omit `-a` or it overwrites existing groups!)* |
| `sudo usermod -aG sudo intern1` | Grant `sudo` admin privileges (use `wheel` group on RHEL/Amazon Linux) |
| `id intern1` | Verify UID, primary group, and supplementary groups |
| `cat /etc/passwd` / `cat /etc/group` | View system users and groups |
| `sudo userdel -r intern1` | Delete user and remove their home directory (`-r`) |

---

### 3.4 File Permissions & Ownership

Running `ls -l` shows 10 characters like **`-rwxr-xr--`**:

```
  -   rwx   r-x   r--
  |    |     |     |
Type Owner Group Others
(-=file, d=dir)
```

| Symbol | Permission | Numeric (Octal) Value |
|--------|------------|-----------------------|
| `r` | Read | **4** |
| `w` | Write | **2** |
| `x` | Execute (run script / enter directory) | **1** |

**Common Numeric Permissions:**
- `chmod 755 script.sh` → Owner `rwx` (7), Group `r-x` (5), Others `r-x` (5) — standard for executable scripts & directories.
- `chmod 644 index.html` → Owner `rw-` (6), Group `r--` (4), Others `r--` (4) — standard for web/config files.
- `chmod 600 my-key.pem` → Owner `rw-` (6), no access for anyone else — **required for SSH private keys!**
- `chmod 400 secret.pem` → Owner read-only.

**Ownership (`chown`):**
- `sudo chown intern1:devops app.log` → Change owner to `intern1` and group to `devops`.
- `sudo chown -R www-data:www-data /var/www/html` → Recursively change folder ownership.

---

### 3.5 Memory, CPU & Disk Usage

| Command | What it does |
|---------|--------------|
| `free -h` | Shows RAM & Swap usage in human-readable format (`available` = real free memory!) |
| `top` / `htop` | Live interactive monitor of CPU, RAM, and running processes |
| `ps aux \| grep nginx` | Snapshot of running processes matching `nginx` |
| `df -h` | Disk space used & available per mounted filesystem (`/` full = server crashes!) |
| `du -sh /var/log/*` | Size summary of each subfolder/file inside `/var/log` |
| `vmstat 1 5` | CPU, memory, swap, and I/O stats sampled every 1 second (5 times) |

---

### 3.6 Processes & Services (`systemctl` + Package Installation)

**Package Installation:**

| Task | Ubuntu / Debian (`apt`) | Amazon Linux / RHEL (`dnf` / `yum`) |
|------|-------------------------|-------------------------------------|
| Refresh package index | `sudo apt update` | `sudo dnf check-update` |
| Install package (e.g. `nginx`) | `sudo apt install -y nginx` | `sudo dnf install -y nginx` |
| Remove package | `sudo apt remove -y nginx` | `sudo dnf remove -y nginx` |

**Managing Services with `systemd` (`systemctl`):**

| Command | What it does |
|---------|--------------|
| `sudo systemctl start nginx` | Start the service immediately |
| `sudo systemctl stop nginx` | Stop the service |
| `sudo systemctl restart nginx` | Stop & start (required after major config changes) |
| `sudo systemctl reload nginx` | Reload config without dropping active connections |
| `sudo systemctl enable nginx` | Auto-start the service automatically on server reboot! |
| `sudo systemctl status nginx` | Show whether service is `active (running)` or `failed` |
| `sudo journalctl -u nginx -n 50 --no-pager` | View last 50 systemd log lines for `nginx` |

---

### 3.7 Networking & Troubleshooting

| Command | What it does |
|---------|--------------|
| `ip a` | Show network interfaces and private IP addresses |
| `ss -tulnp` | List all listening TCP/UDP ports (`80`, `443`, `22`) and which process owns them |
| `curl -I http://localhost` | Fetch HTTP response headers to test a local web service |
| `ping -c 4 8.8.8.8` | Test network reachability |
| `dig example.com` / `nslookup example.com` | Test DNS resolution |

---

## 4. Included Practice Scripts (3 Scripts with Explanations)

All three scripts live inside `linux/scripts/`:

### Script 1 – `01-system-health-check.sh` (OS, CPU, Memory & Disk Report)
- **What it teaches:** `set -euo pipefail`, variables, command substitution (`$(...)`), reading `/etc/os-release`, `free`, `df`, `uptime`, and `if` threshold warnings.
- **Line-by-line highlights:**
  - `set -euo pipefail` makes Bash exit immediately on errors or undefined variables (industry best practice).
  - Extracts RAM % via `free -m` + `awk` and Disk `/` % via `df -P /`.
  - Prints `[WARNING]` if Disk usage crosses `80%`.

### Script 2 – `02-user-onboarding.sh` (Automated User, Group & Permission Setup)
- **What it teaches:** Positional arguments (`$1`, `$2`), root/sudo privilege checks (`$EUID`), idempotent checks (`id`, `getent`), `useradd`, `groupadd`, `usermod -aG`, `mkdir`, `chown`, and `chmod`.
- **Usage:** `sudo ./scripts/02-user-onboarding.sh intern_asha intern_devs`
- **Line-by-line highlights:**
  - Safely checks if the group and user already exist before creating them (idempotency!).
  - Creates a shared project workspace `/opt/projects/<group>` owned by `root:<group>` with `2770` permissions (SetGID bit `2` ensures new files automatically inherit the team group!).

### Script 3 – `03-service-install-and-check.sh` (Install, Enable & Verify `nginx`)
- **What it teaches:** Detecting OS package manager (`apt-get` vs `dnf`/`yum`), installing packages non-interactively (`-y`), enabling & starting `systemd` services, verifying listening ports with `ss`, and testing HTTP with `curl`.
- **Usage:** `sudo ./scripts/03-service-install-and-check.sh nginx`

---

## 5. Hands-on Lab Practices (3 Labs)

> Run these labs on an **Ubuntu / Amazon Linux EC2 instance**, **WSL2 Ubuntu**, or a Linux VM.

### Lab 1 – Inspect OS, Memory, Disk & Run the Health Check Script

```bash
# 1) Run basic inspection commands manually
cat /etc/os-release
uname -a
free -h
df -h /

# 2) Make the script executable (rwxr-xr-x = 755) and run it
chmod +x scripts/01-system-health-check.sh
./scripts/01-system-health-check.sh
```

**Explain it:** In `free -h`, why is `available` a better number than `free`? *(Linux uses unused RAM as disk cache to speed up apps and instantly gives it back when needed — `available` reflects how much RAM apps can actually use.)*

---

### Lab 2 – Automate User Creation & Team Permissions

```bash
# 1) Make executable and run with arguments: <username> <groupname>
chmod +x scripts/02-user-onboarding.sh
sudo ./scripts/02-user-onboarding.sh intern_ravi intern_devs

# 2) Verify user, group membership, and folder permissions
id intern_ravi
ls -ld /opt/projects/intern_devs

# 3) Cleanup test user, group & folder when done
sudo userdel -r intern_ravi
sudo groupdel intern_devs
sudo rm -rf /opt/projects/intern_devs
```

**Explain it:** What does `chmod 2770` do compared to `chmod 770`? *(The leading `2` sets the **SetGID** bit on the directory, so any file created inside it automatically belongs to the `intern_devs` group instead of the user's private primary group.)*

---

### Lab 3 – Install & Verify a Service (`nginx`) + Check Logs & Ports

```bash
# 1) Run the service installer script
chmod +x scripts/03-service-install-and-check.sh
sudo ./scripts/03-service-install-and-check.sh nginx

# 2) Inspect systemd status, listening port 80, and logs manually
sudo systemctl status nginx --no-pager
sudo ss -tulnp | grep :80
sudo journalctl -u nginx -n 15 --no-pager

# 3) Cleanup (stop & remove if not needed)
sudo systemctl disable --now nginx
```

---

## 6. Common Mistakes & Quick Quiz

### Common Mistakes
1. Running `usermod -G devops user1` **without `-a`** — removes `user1` from all other groups (including `sudo`)! Always use `usermod -aG`.
2. Setting `chmod 777` to "fix" permission errors — huge security vulnerability allowing any local user/process to modify or execute the file.
3. Forgetting `sudo systemctl enable <service>` after `start` — the service works today, then stays down after the server reboots!
4. Leaving `/var/log` unchecked until Disk `/` hits `100%` (causing databases and SSH logins to fail).

### Quick Quiz
1. Which command shows human-readable RAM usage? *(`free -h`)*
2. What numeric `chmod` permission is required by SSH for a `.pem` private key? *(`600` or `400`)*
3. How do you ensure a service starts automatically when a Linux server reboots? *(`sudo systemctl enable <service>`)*
4. Which command shows which process is listening on port `80`? *(`sudo ss -tulnp | grep :80`)*
