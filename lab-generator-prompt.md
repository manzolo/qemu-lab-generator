# QEMU Lab Generator — Meta-Prompt

> **What is this?** A self-contained prompt you give to an AI (Claude, GPT, etc.) to generate
> a complete, working QEMU-based hands-on lab on **any** topic — firewall, Docker, networking,
> Kubernetes, systemd, etc.

---

## Part 1: How to Use

1. **Copy this entire file.**
2. **Scroll to Part 7 ("YOUR_TOPIC")** at the bottom and fill in the template with your topic details.
3. **Give the whole file to an AI** with the instruction: _"Generate a complete QEMU lab project based on this template."_

### What stays identical (framework — Part 3)
These files are **100% reusable** across any lab topic. The AI must emit them verbatim
(only replacing `{{PLACEHOLDER}}` tokens):

| File | Placeholders |
|------|-------------|
| `scripts/config.sh` | `{{VM_RAM}}`, `{{DATA_DISK_COUNT}}`, `{{VM_COUNT}}`, `{{NETWORK_MODE}}`, `{{CLOUD_IMAGE_FAMILY}}`, `{{HEALTH_CHECK_INTERVAL}}` |
| `scripts/ssh-utils.sh` | _(none — fully reusable)_ |
| `scripts/vm-manager.sh` | _(none — fully reusable)_ |
| `scripts/disk-manager.sh` | `{{PACKAGES}}`, `{{HOSTNAME}}`, `{{INJECT_FILES}}` |
| `scripts/health-monitor.sh` | _(none — fully reusable)_ |
| `scripts/package.sh` | _(none — fully reusable)_ |
| `demos/demo-common.sh` | `{{CLEANUP_COMMANDS}}` |
| `tests/test-common.sh` | `{{CLEANUP_FUNCTIONS}}` |

### What the AI must generate per-topic (Part 4)
- `scripts/{{slug}}-labs.sh` — Lab exercises (one function per lab)
- `scripts/theory.sh` — Theory sections with ASCII art diagrams
- `demos/demo-{{name}}.sh` — Interactive guided tutorials
- `tests/test-{{name}}.sh` — Automated tests with assertions
- `tests/run-all-tests.sh` — Test runner
- `{{slug}}-lab.sh` — Main entry point (banner + menus)
- `docs/cheatsheet.md` — Quick-reference command sheet
- `README.md` — Project documentation
- `inject/` — _(optional)_ Files to inject into the VM via cloud-init

### Placeholder tokens

| Token | Meaning | Example |
|-------|---------|---------|
| `{{LAB_NAME}}` | Human-readable lab name | `Firewall Lab` |
| `{{LAB_SLUG}}` | Lowercase identifier | `firewall` |
| `{{BANNER_LINE}}` | One-line description for banner | `Learn iptables & Wireshark hands-on` |
| `{{VM_RAM}}` | VM RAM in MB | `4096` |
| `{{PACKAGES}}` | YAML list for cloud-init packages | `iptables`, `tcpdump`, etc. |
| `{{HOSTNAME}}` | VM hostname | `firewall-lab` |
| `{{DATA_DISK_COUNT}}` | Number of extra data disks (0-4) | `2` |
| `{{CLEANUP_COMMANDS}}` | SSH commands to clean topic state | `iptables -F`, etc. |
| `{{CLEANUP_FUNCTIONS}}` | Bash functions for test cleanup | `cleanup_iptables()` |
| `{{VM_COUNT}}` | Number of VMs to create (1+) | `2` |
| `{{NETWORK_MODE}}` | Networking mode: `user` or `tap-bridge` | `user` |
| `{{CLOUD_IMAGE_FAMILY}}` | Distro identifier for cloud image | `ubuntu-24.04` |
| `{{HEALTH_CHECK_INTERVAL}}` | Seconds between health checks | `30` |
| `{{INJECT_FILES}}` | List of files in `inject/` to push into VM | `setup.sh`, `config.yaml` |

---

## Part 2: Project Structure

```
{{slug}}-lab/
├── {{slug}}-lab.sh              # Main entry point (chmod +x)
├── lab.conf                     # Optional user overrides
├── README.md
├── scripts/
│   ├── config.sh                # Paths, defaults, colors, logging
│   ├── ssh-utils.sh             # SSH connection helpers
│   ├── vm-manager.sh            # Start/stop/status QEMU VM(s)
│   ├── disk-manager.sh          # Create/delete/list qcow2 disks
│   ├── health-monitor.sh        # Background health-check daemon
│   ├── package.sh               # Package lab as tar.xz/zip
│   ├── {{slug}}-labs.sh         # Lab exercises (topic-specific)
│   └── theory.sh                # Theory & diagrams (topic-specific)
├── demos/
│   ├── demo-common.sh           # Shared demo framework
│   └── demo-{{name}}.sh         # One per guided tutorial
├── tests/
│   ├── test-common.sh           # Shared test framework
│   ├── test-{{name}}.sh         # One per test scenario
│   └── run-all-tests.sh         # Test suite runner
├── inject/                      # Files to inject into VM (optional)
│   └── setup.sh                 # Auto-run on first boot if present
├── .ssh/                        # Generated: ed25519 key pair
├── cloud-init/                  # Generated: user-data, meta-data
├── disks/                       # Generated: qcow2 disk images
├── logs/                        # Generated: runtime logs
└── docs/
    └── cheatsheet.md            # Quick-reference command card
```

**Naming conventions:**
- Main entry: `{{slug}}-lab.sh`
- Lab module: `scripts/{{slug}}-labs.sh`
- Lab functions: `{{slug}}_lab_{{action}}()` (e.g., `firewall_lab_iptables_basics()`)
- Demo files: `demos/demo-{{name}}.sh`
- Demo functions: `demo_{{name}}()` (e.g., `demo_iptables()`)
- Test files: `tests/test-{{name}}.sh`
- Ensure-VM helper: `_{{slug}}_ensure_vm()`
- Per-VM helpers: `_vm_pid_file(n)`, `_vm_ssh_port(n)`, `_vm_os_disk(n)`, etc.
- Health-check: `health_start()`, `health_stop()`, `health_show()`
- Packaging: `package_lab(format)`

---
## Part 3: Framework Files — Copy Verbatim

These files form the reusable infrastructure. Emit them **exactly** as shown,
only replacing `{{PLACEHOLDER}}` tokens with values from Part 7.

---

### 3.1 `scripts/config.sh`

```bash
#!/usr/bin/env bash
# config.sh — Load configuration, defaults, colors, logging utilities
# Requires Bash 4+ for associative arrays (declare -A)

set -euo pipefail

# ── Paths (relative to project root) ──
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DISKS_DIR="$LAB_DIR/disks"
LOGS_DIR="$LAB_DIR/logs"
CLOUD_INIT_DIR="$LAB_DIR/cloud-init"
SCRIPTS_DIR="$LAB_DIR/scripts"
CONF_FILE="$LAB_DIR/lab.conf"
LOG_FILE="$LOGS_DIR/lab-$(date +%Y%m%d-%H%M%S).log"

# ── SSH key paths (E3: SSH key auth) ──
SSH_DIR="$LAB_DIR/.ssh"
VM_SSH_KEY="$SSH_DIR/vm_key"
VM_SSH_PUBKEY="$SSH_DIR/vm_key.pub"

# ── Defaults ──
VM_RAM="${VM_RAM:-{{VM_RAM}}}"
VM_CPUS="${VM_CPUS:-1}"
DATA_DISK_COUNT="${DATA_DISK_COUNT:-{{DATA_DISK_COUNT}}}"
DATA_DISK_SIZE="${DATA_DISK_SIZE:-5G}"
OS_DISK_SIZE="${OS_DISK_SIZE:-10G}"
VM_USER="${VM_USER:-lab}"
VM_PASS="${VM_PASS:-lab}"            # Deprecated fallback — SSH key preferred

# ── Multi-VM defaults (E1) ──
VM_COUNT="${VM_COUNT:-{{VM_COUNT}}}"
NETWORK_MODE="${NETWORK_MODE:-{{NETWORK_MODE}}}"   # "user" or "tap-bridge"
BRIDGE_NAME="${BRIDGE_NAME:-br-lab}"

# ── Multi-distro defaults (E6) ──
CLOUD_IMAGE_FAMILY="${CLOUD_IMAGE_FAMILY:-{{CLOUD_IMAGE_FAMILY}}}"

declare -A CLOUD_IMAGE_URLS=(
    [ubuntu-24.04]="https://cloud-images.ubuntu.com/releases/24.04/release/ubuntu-24.04-server-cloudimg-amd64.img"
    [debian-12]="https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2"
    [fedora-40]="https://download.fedoraproject.org/pub/fedora/linux/releases/40/Cloud/x86_64/images/Fedora-Cloud-Base-Generic-40-1.14.x86_64.qcow2"
    [rocky-9]="https://download.rockylinux.org/pub/rocky/9/images/x86_64/Rocky-9-GenericCloud-Base.latest.x86_64.qcow2"
    [alpine-3.18]="https://dl-cdn.alpinelinux.org/alpine/v3.18/releases/cloud/nocloud_alpine-3.18.0-x86_64-bios-cloudinit-r0.qcow2"
)

declare -A DISTRO_SSH_SERVICE=(
    [ubuntu-24.04]="ssh"
    [debian-12]="ssh"
    [fedora-40]="sshd"
    [rocky-9]="sshd"
    [alpine-3.18]="sshd"
)

declare -A DISTRO_PKG_INSTALL=(
    [ubuntu-24.04]="apt-get install -y"
    [debian-12]="apt-get install -y"
    [fedora-40]="dnf install -y"
    [rocky-9]="dnf install -y"
    [alpine-3.18]="apk add"
)

CLOUD_IMAGE_URL="${CLOUD_IMAGE_URL:-${CLOUD_IMAGE_URLS[$CLOUD_IMAGE_FAMILY]:-${CLOUD_IMAGE_URLS[ubuntu-24.04]}}}"

# ── Health-check defaults (E5) ──
ENABLE_HEALTH_CHECK="${ENABLE_HEALTH_CHECK:-0}"
HEALTH_CHECK_INTERVAL="${HEALTH_CHECK_INTERVAL:-{{HEALTH_CHECK_INTERVAL}}}"
HEALTH_CHECK_LOG="$LOGS_DIR/health-check.log"
HEALTH_CHECK_PID_FILE="$LAB_DIR/.health-check.pid"

# ── File injection defaults (E7) ──
INJECT_DIR="$LAB_DIR/inject"
INJECT_TARGET="/home/lab/setup"

# ── Load user config (overrides defaults) ──
if [[ -f "$CONF_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$CONF_FILE"
fi

# ── Per-VM path helpers (E1: Multi-VM) ──
_vm_pid_file()      { echo "$LAB_DIR/vm${1:-1}.pid"; }
_vm_monitor_sock()  { echo "$LAB_DIR/vm${1:-1}.sock"; }
_vm_ssh_port()      { local n="${1:-1}"; echo $(( 2222 + n - 1 )); }
_vm_os_disk()       { local n="${1:-1}"; if (( n == 1 )); then echo "$DISKS_DIR/os.qcow2"; else echo "$DISKS_DIR/os-vm${n}.qcow2"; fi; }
_vm_seed_iso()      { local n="${1:-1}"; if (( n == 1 )); then echo "$DISKS_DIR/seed.iso"; else echo "$DISKS_DIR/seed-vm${n}.iso"; fi; }

# ── Backward-compat aliases (single-VM) ──
PID_FILE="$(_vm_pid_file 1)"
MONITOR_SOCK="$(_vm_monitor_sock 1)"
VM_SSH_PORT="${VM_SSH_PORT:-$(_vm_ssh_port 1)}"
OS_DISK="$(_vm_os_disk 1)"
SEED_ISO="$(_vm_seed_iso 1)"

# ── Derived paths ──
CLOUD_IMAGE_FILE="$DISKS_DIR/${CLOUD_IMAGE_FAMILY}-cloud.img"

# ── RAM warning (E2) ──
if (( VM_RAM < 2048 )); then
    echo -e "\033[1;33m[WARN] VM_RAM=${VM_RAM}MB is below 2048MB. Some packages may fail to install.\033[0m" >&2
fi

# ── Ensure directories exist ──
mkdir -p "$DISKS_DIR" "$LOGS_DIR" "$CLOUD_INIT_DIR" "$SSH_DIR"

# ── SSH key management (E3) ──
ensure_ssh_key() {
    if [[ -f "$VM_SSH_KEY" && -f "$VM_SSH_PUBKEY" ]]; then
        return 0
    fi
    info "Generating ed25519 SSH key pair for VM access..."
    ssh-keygen -t ed25519 -f "$VM_SSH_KEY" -N "" -C "lab-vm-key" >/dev/null 2>&1
    chmod 600 "$VM_SSH_KEY"
    chmod 644 "$VM_SSH_PUBKEY"
    success "SSH key pair created in ${SSH_DIR}/"
}

# ── Colors ──
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BLUE='\033[0;34m'
BOLD='\033[1m'
DIM='\033[2m'
RESET='\033[0m'

# ── Logging ──
_log() {
    local level="$1" color="$2" msg="$3"
    local ts
    ts="$(date '+%H:%M:%S')"
    echo -e "${DIM}[${ts}]${RESET} ${color}${level}${RESET} ${msg}"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${level} ${msg}" >> "$LOG_FILE" 2>/dev/null || true
}

log()     { _log "INFO" "$CYAN"   "$*"; }
info()    { _log "INFO" "$CYAN"   "$*"; }
warn()    { _log "WARN" "$YELLOW" "$*"; }
error()   { _log "ERR " "$RED"    "$*"; }
success() { _log " OK " "$GREEN"  "$*"; }

# ── Confirmation prompt ──
confirm() {
    local msg="${1:-Are you sure?}"
    echo -en "${YELLOW}${msg} [Y/n]: ${RESET}"
    read -r reply
    [[ ! "$reply" =~ ^[Nn]$ ]]
}

# ── Dependency checker ──
require_cmd() {
    local cmd="$1"
    local hint="${2:-}"
    if ! command -v "$cmd" &>/dev/null; then
        error "Required command '${cmd}' not found."
        [[ -n "$hint" ]] && echo -e "  ${DIM}Hint: ${hint}${RESET}"
        return 1
    fi
}

# ── Check all host dependencies ──
check_dependencies() {
    local ok=true
    info "Checking host dependencies..."

    require_cmd qemu-system-x86_64 "Install: sudo apt install qemu-system-x86" || ok=false
    require_cmd qemu-img           "Install: sudo apt install qemu-utils"       || ok=false
    require_cmd ssh                "Install: sudo apt install openssh-client"   || ok=false
    require_cmd ssh-keygen         "Install: sudo apt install openssh-client"   || ok=false

    # sshpass is optional — SSH key auth is preferred (E3)
    if ! command -v sshpass &>/dev/null; then
        warn "sshpass not found — SSH key authentication will be used (recommended)."
    fi

    # Need either cloud-localds or genisoimage for cloud-init
    if command -v cloud-localds &>/dev/null; then
        CLOUD_INIT_TOOL="cloud-localds"
    elif command -v genisoimage &>/dev/null; then
        CLOUD_INIT_TOOL="genisoimage"
    else
        error "Need 'cloud-localds' (cloud-image-utils) or 'genisoimage'."
        echo -e "  ${DIM}Install: sudo apt install cloud-image-utils${RESET}"
        ok=false
    fi

    # Bash 4+ check for associative arrays
    if (( BASH_VERSINFO[0] < 4 )); then
        error "Bash 4+ is required (for associative arrays). Found: ${BASH_VERSION}"
        ok=false
    fi

    if $ok; then
        success "All dependencies satisfied."
    else
        error "Missing dependencies — install them and retry."
        return 1
    fi
}

# ── SSH base options ──
SSH_OPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5"

# ── Horizontal rule ──
hr() {
    echo -e "${DIM}$(printf '%.0s─' {1..60})${RESET}"
}

# ── Section header ──
section() {
    echo ""
    hr
    echo -e "${BOLD}${CYAN}  $*${RESET}"
    hr
    echo ""
}

# ── Pause for user to read ──
pause() {
    echo ""
    echo -en "${DIM}Press Enter to continue...${RESET}"
    read -r
}
```

---
### 3.2 `scripts/ssh-utils.sh`

```bash
#!/usr/bin/env bash
# ssh-utils.sh — SSH connection helpers for guest interaction
# Supports SSH key auth (preferred) with sshpass fallback
# All functions accept optional trailing vm_num parameter (default: 1)

# Guard against double-sourcing
[[ -n "${_SSH_UTILS_LOADED:-}" ]] && return 0
_SSH_UTILS_LOADED=1

# ── Source config if not already loaded ──
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/config.sh"

# ── SSH command base (E3: key auth + E1: multi-VM) ──
_ssh_cmd() {
    local args=("$@")
    local vm_num=1
    local cmd_args=("${args[@]}")

    # Check if last argument looks like a bare vm_num (integer only)
    if (( ${#args[@]} > 1 )) && [[ "${args[-1]}" =~ ^[0-9]+$ ]]; then
        vm_num="${args[-1]}"
        cmd_args=("${args[@]:0:${#args[@]}-1}")
    fi

    local port
    port="$(_vm_ssh_port "$vm_num")"

    if [[ -f "$VM_SSH_KEY" ]]; then
        # SSH key authentication (preferred)
        # shellcheck disable=SC2086
        ssh $SSH_OPTS -i "$VM_SSH_KEY" -p "$port" "${VM_USER}@localhost" "${cmd_args[@]}"
    elif command -v sshpass &>/dev/null; then
        # Fallback: password authentication via sshpass
        # shellcheck disable=SC2086
        sshpass -p "$VM_PASS" ssh $SSH_OPTS -p "$port" "${VM_USER}@localhost" "${cmd_args[@]}"
    else
        error "No SSH key found and sshpass not installed. Run Setup first."
        return 1
    fi
}

# ── Check SSH connectivity (quick test) ──
ssh_check() {
    local vm_num="${1:-1}"
    _ssh_cmd "echo ok" "$vm_num" &>/dev/null
}

# ── Wait for SSH to become available ──
ssh_wait() {
    local timeout="${1:-120}"
    local vm_num="${2:-1}"
    local elapsed=0
    local interval=3
    local port
    port="$(_vm_ssh_port "$vm_num")"

    info "Waiting for SSH on port ${port} [VM ${vm_num}] (timeout: ${timeout}s)..."

    while (( elapsed < timeout )); do
        if ssh_check "$vm_num"; then
            success "SSH connection established [VM ${vm_num}]."
            return 0
        fi
        sleep "$interval"
        elapsed=$(( elapsed + interval ))
        printf "  ${DIM}%3ds / %ds ...${RESET}\r" "$elapsed" "$timeout"
    done

    echo ""
    error "SSH connection timed out after ${timeout}s [VM ${vm_num}]."
    return 1
}

# ── Execute command on guest ──
ssh_exec() {
    local cmd="$1"
    local vm_num="${2:-1}"
    _ssh_cmd "$cmd" "$vm_num"
}

# ── Execute command with educational display ──
ssh_exec_show() {
    local cmd="$1"
    local explanation="${2:-}"
    local vm_num="${3:-1}"

    if [[ -n "$explanation" ]]; then
        echo ""
        echo -e "${CYAN}${explanation}${RESET}"
    fi

    if (( VM_COUNT > 1 )); then
        echo -e "${DIM}  [VM ${vm_num}]${RESET} ${DIM}\$ ${BOLD}${cmd}${RESET}"
    else
        echo -e "${DIM}  \$ ${BOLD}${cmd}${RESET}"
    fi
    hr
    local output
    if output=$(ssh_exec "$cmd" "$vm_num" 2>&1); then
        echo "$output"
    else
        local rc=$?
        echo "$output"
        echo -e "${YELLOW}  (command exited with code ${rc})${RESET}"
    fi
    hr
    echo ""
}

# ── Open interactive SSH session ──
ssh_interactive() {
    local vm_num="${1:-1}"
    local port
    port="$(_vm_ssh_port "$vm_num")"

    info "Opening interactive SSH session to VM ${vm_num} (type 'exit' to return)..."
    echo ""

    if [[ -f "$VM_SSH_KEY" ]]; then
        # shellcheck disable=SC2086
        ssh $SSH_OPTS -i "$VM_SSH_KEY" -p "$port" "${VM_USER}@localhost"
    elif command -v sshpass &>/dev/null; then
        # shellcheck disable=SC2086
        sshpass -p "$VM_PASS" ssh $SSH_OPTS -p "$port" "${VM_USER}@localhost"
    else
        error "No SSH key found and sshpass not installed."
        return 1
    fi
}
```

---
### 3.3 `scripts/vm-manager.sh`

```bash
#!/usr/bin/env bash
# vm-manager.sh — Start/stop/status QEMU VM(s)
# All functions accept optional vm_num parameter (default: 1)

# Guard against double-sourcing
[[ -n "${_VM_MANAGER_LOADED:-}" ]] && return 0
_VM_MANAGER_LOADED=1

# ── Source dependencies ──
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/config.sh"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/ssh-utils.sh"

# ── Check if VM is running ──
vm_is_running() {
    local vm_num="${1:-1}"
    local pid_file
    pid_file="$(_vm_pid_file "$vm_num")"
    if [[ -f "$pid_file" ]]; then
        local pid
        pid=$(<"$pid_file")
        if kill -0 "$pid" 2>/dev/null; then
            return 0
        else
            rm -f "$pid_file"
            return 1
        fi
    fi
    return 1
}

# ── Start VM ──
vm_start() {
    local vm_num="${1:-1}"
    local pid_file monitor_sock os_disk seed_iso ssh_port
    pid_file="$(_vm_pid_file "$vm_num")"
    monitor_sock="$(_vm_monitor_sock "$vm_num")"
    os_disk="$(_vm_os_disk "$vm_num")"
    seed_iso="$(_vm_seed_iso "$vm_num")"
    ssh_port="$(_vm_ssh_port "$vm_num")"

    if vm_is_running "$vm_num"; then
        info "VM ${vm_num} is already running (PID: $(<"$pid_file"))."
        return 0
    fi

    if [[ ! -f "$os_disk" ]]; then
        error "OS disk not found for VM ${vm_num}. Run Setup first."
        return 1
    fi
    if [[ ! -f "$seed_iso" ]]; then
        error "Cloud-init seed ISO not found for VM ${vm_num}. Run Setup first."
        return 1
    fi

    local debug="${VM_DEBUG:-0}"

    section "Starting QEMU VM ${vm_num}"
    info "RAM: ${VM_RAM}MB | CPUs: ${VM_CPUS} | SSH port: ${ssh_port}"

    local qemu_cmd=(
        qemu-system-x86_64
        -machine accel=kvm:tcg
        -m "$VM_RAM"
        -smp "$VM_CPUS"
        -drive "file=${os_disk},format=qcow2,if=none,id=os"
        -device "virtio-blk-pci,drive=os,bootindex=0"
        -cdrom "$seed_iso"
    )

    # Add data disks with serial numbers (only for VM 1)
    if (( vm_num == 1 )); then
        for i in $(seq 1 "$DATA_DISK_COUNT"); do
            local num
            num=$(printf "%02d" "$i")
            local disk_file="$DISKS_DIR/data-${num}.qcow2"
            if [[ -f "$disk_file" ]]; then
                local drive_id="data${num}"
                qemu_cmd+=(-drive "file=${disk_file},format=qcow2,if=none,id=${drive_id}")
                qemu_cmd+=(-device "virtio-blk-pci,drive=${drive_id},serial=DISK-DATA${num}")
            fi
        done
    fi

    # Networking (E1: multi-VM)
    if [[ "$NETWORK_MODE" == "tap-bridge" ]]; then
        local tap_dev="tap-vm${vm_num}"
        local mac
        mac=$(printf '52:54:00:12:34:%02x' "$vm_num")
        qemu_cmd+=(-nic "tap,ifname=${tap_dev},script=no,downscript=no,mac=${mac}")
    else
        qemu_cmd+=(-nic "user,hostfwd=tcp::${ssh_port}-:22")
    fi

    qemu_cmd+=(
        -monitor "unix:${monitor_sock},server,nowait"
        -pidfile "$pid_file"
    )

    if [[ "$debug" == "true" || "$debug" == "1" ]]; then
        qemu_cmd+=(-daemonize)
        info "DEBUG mode: QEMU graphical window will open"
        info "Launching QEMU VM ${vm_num}..."
        "${qemu_cmd[@]}" 2>&1 || { error "Failed to start QEMU VM ${vm_num}."; return 1; }
        sleep 1
        if ! vm_is_running "$vm_num"; then error "VM ${vm_num} process did not start."; return 1; fi
        success "VM ${vm_num} started (PID: $(<"$pid_file"))."
        ssh_wait "${VM_SSH_TIMEOUT:-300}" "$vm_num" || { error "VM ${vm_num} started but SSH is not reachable."; return 1; }
    else
        qemu_cmd+=(-display none -serial null -daemonize)
        info "Launching QEMU VM ${vm_num}..."
        "${qemu_cmd[@]}" 2>&1 || { error "Failed to start QEMU VM ${vm_num}."; return 1; }
        sleep 1
        if vm_is_running "$vm_num"; then
            success "VM ${vm_num} started (PID: $(<"$pid_file"))."
        else
            error "VM ${vm_num} process did not start."; return 1
        fi
        ssh_wait "${VM_SSH_TIMEOUT:-300}" "$vm_num" || { error "VM ${vm_num} started but SSH is not reachable."; return 1; }
    fi

    success "VM ${vm_num} is ready!"
}

# ── Stop VM ──
vm_stop() {
    local vm_num="${1:-1}"
    local pid_file monitor_sock
    pid_file="$(_vm_pid_file "$vm_num")"
    monitor_sock="$(_vm_monitor_sock "$vm_num")"

    if ! vm_is_running "$vm_num"; then
        info "VM ${vm_num} is not running."
        return 0
    fi

    local pid
    pid=$(<"$pid_file")
    info "Stopping VM ${vm_num} (PID: ${pid})..."

    if ssh_check "$vm_num"; then
        info "Sending 'sudo poweroff' via SSH..."
        ssh_exec "sudo poweroff" "$vm_num" 2>/dev/null || true
        local waited=0
        while (( waited < 30 )); do
            if ! kill -0 "$pid" 2>/dev/null; then
                rm -f "$pid_file" "$monitor_sock"
                success "VM ${vm_num} stopped gracefully."
                return 0
            fi
            sleep 2
            waited=$(( waited + 2 ))
        done
        warn "Graceful shutdown timed out."
    fi

    if [[ -S "$monitor_sock" ]] && command -v socat &>/dev/null; then
        info "Sending 'quit' via QEMU monitor..."
        echo "quit" | socat - UNIX-CONNECT:"$monitor_sock" 2>/dev/null || true
        sleep 3
        if ! kill -0 "$pid" 2>/dev/null; then
            rm -f "$pid_file" "$monitor_sock"
            success "VM ${vm_num} stopped via monitor."
            return 0
        fi
    fi

    warn "Sending SIGTERM to PID ${pid}..."
    kill "$pid" 2>/dev/null || true
    sleep 2
    if kill -0 "$pid" 2>/dev/null; then
        warn "Sending SIGKILL..."
        kill -9 "$pid" 2>/dev/null || true
    fi
    rm -f "$pid_file" "$monitor_sock"
    success "VM ${vm_num} stopped."
}

# ── VM status ──
vm_status() {
    local vm_num="${1:-1}"
    local pid_file ssh_port
    pid_file="$(_vm_pid_file "$vm_num")"
    ssh_port="$(_vm_ssh_port "$vm_num")"

    if vm_is_running "$vm_num"; then
        local pid
        pid=$(<"$pid_file")
        echo -e "${GREEN}${BOLD}VM ${vm_num} is RUNNING${RESET} (PID: ${pid})"
        echo -e "  SSH port: ${ssh_port}"
        if ssh_check "$vm_num"; then
            echo -e "  SSH: ${GREEN}reachable${RESET}"
        else
            echo -e "  SSH: ${RED}not reachable${RESET}"
        fi
    else
        echo -e "${RED}${BOLD}VM ${vm_num} is STOPPED${RESET}"
    fi
}

# ── Open interactive SSH to VM ──
vm_ssh() {
    local vm_num="${1:-1}"
    if ! vm_is_running "$vm_num"; then error "VM ${vm_num} is not running."; return 1; fi
    if ! ssh_check "$vm_num"; then error "VM ${vm_num} is running but SSH is not reachable."; return 1; fi
    ssh_interactive "$vm_num"
}

# ── Convenience: operate on all VMs (E1) ──
vm_start_all() { for n in $(seq 1 "$VM_COUNT"); do vm_start "$n"; done; }
vm_stop_all()  { for n in $(seq 1 "$VM_COUNT"); do vm_stop "$n"; done; }
vm_status_all(){ for n in $(seq 1 "$VM_COUNT"); do vm_status "$n"; echo ""; done; }
```

---
### 3.4 `scripts/disk-manager.sh`

Replace `{{PACKAGES}}` with the YAML-indented package list and `{{HOSTNAME}}` with the VM hostname.

```bash
#!/usr/bin/env bash
# disk-manager.sh — Create/delete/list/replace qcow2 disk images
# Supports multi-VM, SSH key auth, multi-distro, file injection

# Guard against double-sourcing
[[ -n "${_DISK_MANAGER_LOADED:-}" ]] && return 0
_DISK_MANAGER_LOADED=1

# ── Source config if not already loaded ──
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/config.sh"

# ── Download cloud image if needed (E6: multi-distro) ──
disk_download_cloud_image() {
    if [[ -f "$CLOUD_IMAGE_FILE" ]]; then
        info "Cloud image already exists: $(basename "$CLOUD_IMAGE_FILE") [${CLOUD_IMAGE_FAMILY}]"
        return 0
    fi

    section "Downloading Cloud Image (${CLOUD_IMAGE_FAMILY})"
    info "URL: $CLOUD_IMAGE_URL"
    info "Destination: $CLOUD_IMAGE_FILE"
    echo ""

    if command -v wget &>/dev/null; then
        wget -O "$CLOUD_IMAGE_FILE" "$CLOUD_IMAGE_URL"
    elif command -v curl &>/dev/null; then
        curl -L -o "$CLOUD_IMAGE_FILE" "$CLOUD_IMAGE_URL"
    else
        error "Need wget or curl to download image."
        return 1
    fi

    success "Cloud image downloaded [${CLOUD_IMAGE_FAMILY}]."
}

# ── Create OS disk(s) from cloud image (E1: multi-VM) ──
disk_create_os() {
    disk_download_cloud_image || return 1

    for n in $(seq 1 "$VM_COUNT"); do
        local os_disk
        os_disk="$(_vm_os_disk "$n")"
        if [[ -f "$os_disk" ]]; then
            info "OS disk already exists for VM ${n}: $(basename "$os_disk")"
            continue
        fi
        info "Creating OS disk for VM ${n} from cloud image..."
        cp "$CLOUD_IMAGE_FILE" "$os_disk"
        qemu-img resize "$os_disk" "$OS_DISK_SIZE"
        success "OS disk created for VM ${n}: $(basename "$os_disk") (${OS_DISK_SIZE})"
    done
}

# ── Create data disks ──
disk_create_data() {
    local count="${1:-$DATA_DISK_COUNT}"
    if (( count == 0 )); then
        info "No data disks configured (DATA_DISK_COUNT=0)."
        return 0
    fi
    info "Creating ${count} data disks (${DATA_DISK_SIZE} each)..."

    for i in $(seq 1 "$count"); do
        local num
        num=$(printf "%02d" "$i")
        local disk_file="$DISKS_DIR/data-${num}.qcow2"
        if [[ -f "$disk_file" ]]; then
            info "  data-${num}.qcow2 already exists, skipping."
        else
            qemu-img create -f qcow2 "$disk_file" "$DATA_DISK_SIZE" >/dev/null
            success "  Created data-${num}.qcow2 (${DATA_DISK_SIZE})"
        fi
    done
}

# ── List files in inject/ directory (E7) ──
inject_list() {
    if [[ ! -d "$INJECT_DIR" ]]; then
        return 0
    fi
    find "$INJECT_DIR" -type f -printf '%P\n' 2>/dev/null | sort
}

# ── Generate cloud-init seed ISO (E1+E3+E6+E7) ──
disk_create_cloud_init() {
    local vm_num="${1:-1}"
    local seed_iso
    seed_iso="$(_vm_seed_iso "$vm_num")"

    if [[ -f "$seed_iso" ]]; then
        info "Cloud-init seed ISO already exists for VM ${vm_num}."
        return 0
    fi

    # Ensure SSH key exists (E3)
    ensure_ssh_key

    local ssh_pubkey=""
    if [[ -f "$VM_SSH_PUBKEY" ]]; then
        ssh_pubkey=$(<"$VM_SSH_PUBKEY")
    fi

    # Per-VM hostname (E1)
    local vm_hostname="{{HOSTNAME}}"
    if (( VM_COUNT > 1 )); then
        vm_hostname="{{HOSTNAME}}-vm${vm_num}"
    fi

    # Determine SSH service name for this distro (E6)
    local ssh_svc="${DISTRO_SSH_SERVICE[$CLOUD_IMAGE_FAMILY]:-ssh}"

    info "Generating cloud-init configuration for VM ${vm_num} [${CLOUD_IMAGE_FAMILY}]..."

    # ── Build user-data ──
    local userdata_file="$CLOUD_INIT_DIR/user-data-vm${vm_num}"

    cat > "$userdata_file" << USERDATA_HEREDOC
#cloud-config
hostname: ${vm_hostname}
manage_etc_hosts: true

users:
  - name: ${VM_USER}
    sudo: ALL=(ALL) NOPASSWD:ALL
    shell: /bin/bash
    groups: [sudo]
    ssh_authorized_keys:
      - ${ssh_pubkey}

ssh_pwauth: false

package_update: true
packages:
{{PACKAGES}}

runcmd:
  - systemctl enable ${ssh_svc}
  - systemctl start ${ssh_svc}
USERDATA_HEREDOC

    # ── File injection (E7): scan inject/ dir ──
    if [[ -d "$INJECT_DIR" ]] && [[ -n "$(inject_list)" ]]; then
        info "Injecting files from ${INJECT_DIR}/ into VM ${vm_num}..."

        echo "" >> "$userdata_file"
        echo "write_files:" >> "$userdata_file"

        while IFS= read -r relpath; do
            local src="$INJECT_DIR/$relpath"
            local dest="${INJECT_TARGET}/${relpath}"
            local encoded
            encoded=$(base64 -w0 < "$src")

            cat >> "$userdata_file" << INJECT_EOF
  - path: ${dest}
    encoding: b64
    content: ${encoded}
    permissions: '0755'
    owner: ${VM_USER}:${VM_USER}
INJECT_EOF
            info "  Injected: ${relpath} -> ${dest}"
        done < <(inject_list)

        # Auto-run inject/setup.sh if it exists
        if [[ -f "$INJECT_DIR/setup.sh" ]]; then
            cat >> "$userdata_file" << SETUP_EOF

runcmd:
  - systemctl enable ${ssh_svc}
  - systemctl start ${ssh_svc}
  - mkdir -p ${INJECT_TARGET}
  - chown -R ${VM_USER}:${VM_USER} ${INJECT_TARGET}
  - su - ${VM_USER} -c "bash ${INJECT_TARGET}/setup.sh" || true
SETUP_EOF
        fi

        # NOTE: cloud-init user-data has a ~16KB limit.
        local udata_size
        udata_size=$(wc -c < "$userdata_file")
        if (( udata_size > 16000 )); then
            warn "user-data is ${udata_size} bytes — close to cloud-init 16KB limit!"
            warn "Consider reducing the number/size of injected files."
        fi
    fi

    # ── meta-data ──
    local metadata_file="$CLOUD_INIT_DIR/meta-data-vm${vm_num}"
    cat > "$metadata_file" << META_EOF
instance-id: ${vm_hostname}-001
local-hostname: ${vm_hostname}
META_EOF

    # ── Build ISO ──
    if [[ "${CLOUD_INIT_TOOL:-}" == "cloud-localds" ]]; then
        cloud-localds "$seed_iso" "$userdata_file" "$metadata_file"
    elif [[ "${CLOUD_INIT_TOOL:-}" == "genisoimage" ]]; then
        genisoimage -output "$seed_iso" -volid cidata -joliet -rock \
            "$userdata_file" "$metadata_file"
    else
        if command -v cloud-localds &>/dev/null; then
            cloud-localds "$seed_iso" "$userdata_file" "$metadata_file"
        elif command -v genisoimage &>/dev/null; then
            genisoimage -output "$seed_iso" -volid cidata -joliet -rock \
                "$userdata_file" "$metadata_file"
        else
            error "No tool found to create cloud-init ISO."
            return 1
        fi
    fi

    success "Cloud-init seed ISO created for VM ${vm_num}."
}

# ── Create cloud-init for all VMs ──
disk_create_all_cloud_init() {
    for n in $(seq 1 "$VM_COUNT"); do
        disk_create_cloud_init "$n"
    done
}

# ── Delete all data disks ──
disk_delete_all() {
    if ! confirm "Delete ALL data disks?"; then
        info "Cancelled."
        return 0
    fi
    local count=0
    for f in "$DISKS_DIR"/data-*.qcow2; do
        [[ -f "$f" ]] || continue
        rm -f "$f"
        count=$((count + 1))
    done
    success "Deleted ${count} data disk(s)."
}

# ── Replace a single data disk ──
disk_replace() {
    local num
    num=$(printf "%02d" "$1")
    local disk_file="$DISKS_DIR/data-${num}.qcow2"
    info "Replacing data-${num}.qcow2 (simulating new blank drive)..."
    rm -f "$disk_file"
    qemu-img create -f qcow2 "$disk_file" "$DATA_DISK_SIZE" >/dev/null
    success "Replaced data-${num}.qcow2 with a fresh ${DATA_DISK_SIZE} disk."
}

# ── List all disks ──
disk_list() {
    section "Disk Inventory"
    printf "${BOLD}  %-25s %-12s %-10s${RESET}\n" "FILE" "VIRTUAL SIZE" "STATUS"
    hr

    for n in $(seq 1 "$VM_COUNT"); do
        local os_disk label
        os_disk="$(_vm_os_disk "$n")"
        label="$(basename "$os_disk")"
        if [[ -f "$os_disk" ]]; then
            printf "  %-25s %-12s ${GREEN}%-10s${RESET}\n" "$label" "${OS_DISK_SIZE}" "ready"
        else
            printf "  %-25s %-12s ${RED}%-10s${RESET}\n" "$label" "-" "missing"
        fi
    done

    for n in $(seq 1 "$VM_COUNT"); do
        local seed_iso label
        seed_iso="$(_vm_seed_iso "$n")"
        label="$(basename "$seed_iso")"
        if [[ -f "$seed_iso" ]]; then
            printf "  %-25s %-12s ${GREEN}%-10s${RESET}\n" "$label" "cloud-init" "ready"
        else
            printf "  %-25s %-12s ${RED}%-10s${RESET}\n" "$label" "-" "missing"
        fi
    done

    for i in $(seq 1 "$DATA_DISK_COUNT"); do
        local num disk_file
        num=$(printf "%02d" "$i")
        disk_file="$DISKS_DIR/data-${num}.qcow2"
        if [[ -f "$disk_file" ]]; then
            printf "  %-25s %-12s ${GREEN}%-10s${RESET}\n" "data-${num}.qcow2" "${DATA_DISK_SIZE}" "ready"
        else
            printf "  %-25s %-12s ${RED}%-10s${RESET}\n" "data-${num}.qcow2" "-" "missing"
        fi
    done
    echo ""
}

# ── Full reset (E1+E3) ──
disk_reset() {
    if ! confirm "DELETE ALL disks (OS, data, cloud-init, SSH keys)? This is irreversible!"; then
        info "Cancelled."
        return 0
    fi
    rm -f "$DISKS_DIR"/*.qcow2 "$DISKS_DIR"/*.iso "$DISKS_DIR"/*.img
    rm -f "$CLOUD_INIT_DIR"/user-data* "$CLOUD_INIT_DIR"/meta-data*
    rm -f "$SSH_DIR"/vm_key "$SSH_DIR"/vm_key.pub
    rm -f "$LAB_DIR"/vm*.pid "$LAB_DIR"/vm*.sock
    success "All disks, cloud-init files, and SSH keys removed."
}
```

**How to fill `{{PACKAGES}}`:** Emit a YAML-indented list under `packages:`. Example:
```yaml
packages:
  - iptables
  - tcpdump
  - tshark
  - wireshark-common
  - nmap
```

---
### 3.5 `demos/demo-common.sh`

Replace `{{CLEANUP_COMMANDS}}` with topic-specific SSH cleanup commands inside `demo_cleanup_start()`.

```bash
#!/usr/bin/env bash
# ──────────────────────────────────────────────────────────────
#  demo-common.sh — Shared framework for interactive demos
# ──────────────────────────────────────────────────────────────
[[ -n "${_DEMO_COMMON_LOADED:-}" ]] && return 0
_DEMO_COMMON_LOADED=1

DEMO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$DEMO_DIR/.." && pwd)"

source "$PROJECT_DIR/scripts/config.sh"
source "$PROJECT_DIR/scripts/ssh-utils.sh"
source "$PROJECT_DIR/scripts/vm-manager.sh"

STEP_COUNT=0

demo_header() {
    local title="$1"
    local description="$2"
    clear
    echo ""
    echo -e "${BOLD}${CYAN}  ╔══════════════════════════════════════════════════════╗${RESET}"
    echo -e "${BOLD}${CYAN}  ║  GUIDED DEMO: ${title}$(printf '%*s' $(( 38 - ${#title} )) '')║${RESET}"
    echo -e "${BOLD}${CYAN}  ╚══════════════════════════════════════════════════════╝${RESET}"
    echo ""
    echo -e "  ${description}"
    echo ""
    hr
    echo -e "  ${DIM}Controls:  [Enter] run  |  [s] skip  |  [q] quit${RESET}"
    hr
    echo ""
    STEP_COUNT=0
}

demo_note() {
    local text="$1"
    echo ""
    echo -e "  ${YELLOW}┌─ Note ──────────────────────────────────────────────┐${RESET}"
    while IFS= read -r line; do
        echo -e "  ${YELLOW}│${RESET} ${line}"
    done <<< "$text"
    echo -e "  ${YELLOW}└────────────────────────────────────────────────────┘${RESET}"
    echo ""
}

demo_verify() {
    local cmd="$1" pattern="$2" desc="$3"
    local output
    output=$(ssh_exec "$cmd" 2>&1) || true
    if echo "$output" | grep -qE "$pattern"; then
        echo -e "  ${GREEN}✓${RESET} ${desc}"
    else
        echo -e "  ${RED}✗${RESET} ${desc}"
        echo -e "    ${DIM}Output: ${output}${RESET}"
    fi
}

demo_ensure_vm() {
    if ! vm_is_running; then
        echo ""
        error "VM is not running."
        echo -e "  ${CYAN}Start it from the main menu: VM Management > Start VM${RESET}"
        pause
        return 1
    fi
    if ! ssh_check; then
        echo ""
        error "VM is running but SSH is not reachable."
        pause
        return 1
    fi
    return 0
}

demo_cleanup_start() {
    echo -e "  ${DIM}Cleaning up environment...${RESET}"
    # ── Topic-specific cleanup commands go here ──
    # {{CLEANUP_COMMANDS}}
    # Pattern: ssh_exec "<cleanup command> 2>/dev/null || true" 2>/dev/null || true
    echo -e "  ${GREEN}✓${RESET} Environment clean"
    echo ""
}

tutor_step() {
    local step_num="$1" title="$2" cmd="$3" explanation="$4" expected_pattern="${5:-}"
    echo ""
    echo -e "${BOLD}${CYAN}  ═══ Step ${step_num}: ${title} ═══${RESET}"
    echo ""
    while IFS= read -r line; do echo -e "  ${CYAN}${line}${RESET}"; done <<< "$explanation"
    echo ""
    echo -e "  ${DIM}\$${RESET} ${BOLD}${cmd}${RESET}"
    echo ""
    echo -en "  ${YELLOW}[Enter] run  |  [s] skip  |  [q] quit ▸ ${RESET}"
    read -r reply
    case "$reply" in
        s|S) echo -e "  ${DIM}-- skipped --${RESET}"; return 0 ;;
        q|Q) echo ""; info "Demo stopped by user."; return 1 ;;
    esac
    hr
    local output
    output=$(ssh_exec "$cmd" 2>&1) || true
    echo "$output"
    hr
    if [[ -n "$expected_pattern" ]]; then
        echo ""
        if echo "$output" | grep -qE "$expected_pattern"; then
            echo -e "  ${GREEN}✓ Expected result found${RESET}"
        else
            echo -e "  ${RED}✗ Expected pattern not found: ${expected_pattern}${RESET}"
        fi
    fi
    sleep 0.5
    return 0
}

_next_step() { STEP_COUNT=$(( STEP_COUNT + 1 )); }
```

---

### 3.6 `tests/test-common.sh`

Replace `{{CLEANUP_FUNCTIONS}}` with topic-specific cleanup helper functions.

```bash
#!/usr/bin/env bash
# test-common.sh — Shared test framework

set -euo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$TEST_DIR/.." && pwd)"

source "$PROJECT_DIR/scripts/config.sh"
source "$PROJECT_DIR/scripts/ssh-utils.sh"
source "$PROJECT_DIR/scripts/vm-manager.sh"
source "$PROJECT_DIR/scripts/disk-manager.sh"

pause()   { true; }
confirm() { return 0; }

SKIP_SETUP=false
SKIP_VM_TEARDOWN=false
for arg in "$@"; do
    case "$arg" in
        --skip-setup)       SKIP_SETUP=true ;;
        --skip-vm-teardown) SKIP_VM_TEARDOWN=true ;;
        --debug)            export VM_DEBUG=1 ;;
    esac
done

TESTS_PASSED=0
TESTS_FAILED=0
TESTS_TOTAL=0
_CURRENT_TEST=""
_TEST_START_TIME=0

assert_ok() {
    local rc=${PIPESTATUS[0]:-$?}
    local desc="$1"
    TESTS_TOTAL=$(( TESTS_TOTAL + 1 ))
    if [[ "$rc" -eq 0 ]]; then
        TESTS_PASSED=$(( TESTS_PASSED + 1 ))
        echo -e "  ${GREEN}PASS${RESET} ${desc}"
    else
        TESTS_FAILED=$(( TESTS_FAILED + 1 ))
        echo -e "  ${RED}FAIL${RESET} ${desc} (exit code: ${rc})"
    fi
}

assert_fail() {
    local rc=${PIPESTATUS[0]:-$?}
    local desc="$1"
    TESTS_TOTAL=$(( TESTS_TOTAL + 1 ))
    if [[ "$rc" -ne 0 ]]; then
        TESTS_PASSED=$(( TESTS_PASSED + 1 ))
        echo -e "  ${GREEN}PASS${RESET} ${desc}"
    else
        TESTS_FAILED=$(( TESTS_FAILED + 1 ))
        echo -e "  ${RED}FAIL${RESET} ${desc} (expected failure, got exit code 0)"
    fi
}

assert_contains() {
    local output="$1" pattern="$2" desc="$3"
    TESTS_TOTAL=$(( TESTS_TOTAL + 1 ))
    if echo "$output" | grep -qE "$pattern"; then
        TESTS_PASSED=$(( TESTS_PASSED + 1 ))
        echo -e "  ${GREEN}PASS${RESET} ${desc}"
    else
        TESTS_FAILED=$(( TESTS_FAILED + 1 ))
        echo -e "  ${RED}FAIL${RESET} ${desc} (pattern '${pattern}' not found)"
    fi
}

assert_not_contains() {
    local output="$1" pattern="$2" desc="$3"
    TESTS_TOTAL=$(( TESTS_TOTAL + 1 ))
    if ! echo "$output" | grep -qE "$pattern"; then
        TESTS_PASSED=$(( TESTS_PASSED + 1 ))
        echo -e "  ${GREEN}PASS${RESET} ${desc}"
    else
        TESTS_FAILED=$(( TESTS_FAILED + 1 ))
        echo -e "  ${RED}FAIL${RESET} ${desc} (pattern '${pattern}' unexpectedly found)"
    fi
}

test_start() {
    _CURRENT_TEST="$1"
    _TEST_START_TIME=$(date +%s)
    echo ""
    echo -e "${BOLD}${CYAN}━━━ TEST: ${_CURRENT_TEST} ━━━${RESET}"
    echo ""
}

test_end() {
    local elapsed=$(( $(date +%s) - _TEST_START_TIME ))
    echo ""
    echo -e "${DIM}  [${_CURRENT_TEST}] completed in ${elapsed}s${RESET}"
    echo ""
}

# ── Cleanup helpers ──
# {{CLEANUP_FUNCTIONS}}

# ── VM setup / teardown (E1+E3) ──
setup_vm() {
    if [[ "$SKIP_SETUP" == "true" ]]; then
        info "Skipping VM setup (--skip-setup)."
        if ! ssh_check; then error "VM not reachable. Start VM or remove --skip-setup."; return 1; fi
        return 0
    fi
    info "Setting up VM(s) for tests..."
    ensure_ssh_key
    disk_download_cloud_image
    disk_create_os
    disk_create_all_cloud_init
    disk_create_data
    if (( VM_COUNT > 1 )); then vm_start_all; else vm_start; fi
}

teardown_vm() {
    if [[ "$SKIP_VM_TEARDOWN" == "true" ]]; then
        info "Skipping VM teardown (--skip-vm-teardown)."; return 0
    fi
    info "Tearing down VM(s)..."
    if (( VM_COUNT > 1 )); then vm_stop_all || true; else vm_stop || true; fi
}

report_results() {
    echo ""
    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
    echo -e "${BOLD}  TEST RESULTS: ${_CURRENT_TEST:-unknown}${RESET}"
    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
    echo -e "  Total:  ${TESTS_TOTAL}"
    echo -e "  ${GREEN}Passed: ${TESTS_PASSED}${RESET}"
    echo -e "  ${RED}Failed: ${TESTS_FAILED}${RESET}"
    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
    echo ""
    if [[ "$TESTS_FAILED" -gt 0 ]]; then exit 1; fi
    exit 0
}
```

---

### 3.7 `scripts/health-monitor.sh`

```bash
#!/usr/bin/env bash
# health-monitor.sh — Background health-check daemon for VMs

[[ -n "${_HEALTH_MONITOR_LOADED:-}" ]] && return 0
_HEALTH_MONITOR_LOADED=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
source "$SCRIPT_DIR/ssh-utils.sh"

health_start() {
    if [[ "$ENABLE_HEALTH_CHECK" != "1" ]]; then
        warn "Health-check is disabled (ENABLE_HEALTH_CHECK=0)."
        warn "Set ENABLE_HEALTH_CHECK=1 in lab.conf to enable."
        return 0
    fi

    if [[ -f "$HEALTH_CHECK_PID_FILE" ]]; then
        local old_pid
        old_pid=$(<"$HEALTH_CHECK_PID_FILE")
        if kill -0 "$old_pid" 2>/dev/null; then
            info "Health-check already running (PID: ${old_pid})."
            return 0
        else
            rm -f "$HEALTH_CHECK_PID_FILE"
        fi
    fi

    info "Starting health-check daemon (interval: ${HEALTH_CHECK_INTERVAL}s)..."
    (
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] Health-check started" >> "$HEALTH_CHECK_LOG"
        while true; do
            local ts
            ts="$(date '+%Y-%m-%d %H:%M:%S')"
            for n in $(seq 1 "$VM_COUNT"); do
                if ssh_check "$n"; then
                    echo "[$ts] VM ${n}: OK" >> "$HEALTH_CHECK_LOG"
                    printf "." >&2
                else
                    echo "[$ts] VM ${n}: UNREACHABLE" >> "$HEALTH_CHECK_LOG"
                    printf "X" >&2
                fi
            done
            sleep "$HEALTH_CHECK_INTERVAL"
        done
    ) &
    local daemon_pid=$!
    echo "$daemon_pid" > "$HEALTH_CHECK_PID_FILE"
    disown "$daemon_pid" 2>/dev/null || true
    success "Health-check daemon started (PID: ${daemon_pid})."
}

health_stop() {
    if [[ ! -f "$HEALTH_CHECK_PID_FILE" ]]; then
        info "Health-check is not running."; return 0
    fi
    local pid
    pid=$(<"$HEALTH_CHECK_PID_FILE")
    if kill -0 "$pid" 2>/dev/null; then
        kill "$pid" 2>/dev/null || true
        rm -f "$HEALTH_CHECK_PID_FILE"
        success "Health-check daemon stopped (was PID: ${pid})."
    else
        rm -f "$HEALTH_CHECK_PID_FILE"
        info "Health-check was not running (stale PID removed)."
    fi
}

health_show() {
    section "Health-Check Status"
    if [[ -f "$HEALTH_CHECK_PID_FILE" ]]; then
        local pid
        pid=$(<"$HEALTH_CHECK_PID_FILE")
        if kill -0 "$pid" 2>/dev/null; then
            echo -e "  ${GREEN}${BOLD}Health-check is RUNNING${RESET} (PID: ${pid})"
        else
            echo -e "  ${RED}${BOLD}Health-check is STOPPED${RESET} (stale PID)"
            rm -f "$HEALTH_CHECK_PID_FILE"
        fi
    else
        echo -e "  ${RED}${BOLD}Health-check is STOPPED${RESET}"
    fi
    echo ""
    echo -e "  ${BOLD}Recent log entries:${RESET}"
    hr
    if [[ -f "$HEALTH_CHECK_LOG" ]]; then
        tail -20 "$HEALTH_CHECK_LOG" | while IFS= read -r line; do
            if echo "$line" | grep -q "UNREACHABLE"; then
                echo -e "  ${RED}${line}${RESET}"
            else
                echo -e "  ${DIM}${line}${RESET}"
            fi
        done
    else
        echo -e "  ${DIM}(no log entries yet)${RESET}"
    fi
    hr
    echo ""
}
```

---

### 3.8 `scripts/package.sh`

```bash
#!/usr/bin/env bash
# package.sh — Package lab for distribution as tar.xz or zip

[[ -n "${_PACKAGE_LOADED:-}" ]] && return 0
_PACKAGE_LOADED=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

package_lab() {
    local format="${1:-tar.xz}"
    local lab_name
    lab_name="$(basename "$LAB_DIR")"
    local parent_dir
    parent_dir="$(dirname "$LAB_DIR")"
    local timestamp
    timestamp="$(date +%Y%m%d-%H%M%S)"
    local archive_name="${lab_name}-${timestamp}"

    section "Packaging Lab"
    info "Format: ${format}"
    info "Source: ${LAB_DIR}"

    local excludes=(
        "disks/" "logs/" ".ssh/vm_key" ".ssh/vm_key.pub"
        "cloud-init/user-data*" "cloud-init/meta-data*"
        "*.pid" "*.sock" ".git/" "*.qcow2" "*.iso" "*.img"
    )

    case "$format" in
        tar.xz|tar)
            local outfile="${parent_dir}/${archive_name}.tar.xz"
            local exclude_args=()
            for pat in "${excludes[@]}"; do
                exclude_args+=(--exclude="${lab_name}/${pat}")
            done
            info "Creating ${outfile}..."
            tar -cJf "$outfile" -C "$parent_dir" "${exclude_args[@]}" "$lab_name"
            local size
            size=$(du -h "$outfile" | cut -f1)
            success "Package created: ${outfile} (${size})"
            ;;
        zip)
            local outfile="${parent_dir}/${archive_name}.zip"
            require_cmd zip "Install: sudo apt install zip" || return 1
            local exclude_args=()
            for pat in "${excludes[@]}"; do
                exclude_args+=(-x "${lab_name}/${pat}*")
            done
            info "Creating ${outfile}..."
            (cd "$parent_dir" && zip -r "$outfile" "$lab_name" "${exclude_args[@]}")
            local size
            size=$(du -h "$outfile" | cut -f1)
            success "Package created: ${outfile} (${size})"
            ;;
        *)
            error "Unknown format: ${format}. Use 'tar.xz' or 'zip'."
            return 1
            ;;
    esac
}
```

---
## Part 4: Topic-Specific Patterns

These are **code skeletons** with `{{PLACEHOLDER}}` tokens and comments.
The AI must generate complete, working versions of each.

---

### 4.1 `scripts/{{slug}}-labs.sh` — Lab Functions

```bash
#!/usr/bin/env bash
# {{slug}}-labs.sh — {{LAB_NAME}} lab exercises

[[ -n "${_{{SLUG_UPPER}}_LABS_LOADED:-}" ]] && return 0
_{{SLUG_UPPER}}_LABS_LOADED=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
source "$SCRIPT_DIR/ssh-utils.sh"
source "$SCRIPT_DIR/vm-manager.sh"

_{{slug}}_ensure_vm() {
    if ! vm_is_running; then error "VM is not running."; pause; return 1; fi
    if ! ssh_check; then error "SSH is not reachable."; pause; return 1; fi
}

# ── Lab: {{topic_name}} ──
# Repeat for each LAB_TOPICS entry
{{slug}}_lab_{{topic_name}}() {
    _{{slug}}_ensure_vm || return 0
    section "Lab: {{topic_title}}"
    cat << 'EOF'
  {{Brief description}}
  {{What we'll do: numbered list}}
EOF
    echo ""
    ssh_exec_show "{{command}}" "Step 1: {{explanation}}"
    ssh_exec_show "{{command}}" "Step 2: {{explanation}}"
    success "{{completion message}}"
    echo -e "${CYAN}  {{educational note}}${RESET}"
    pause
}

{{slug}}_lab_status() {
    _{{slug}}_ensure_vm || return 0
    section "{{LAB_NAME}} Status"
    ssh_exec_show "{{status command}}" "Current status"
    pause
}

{{slug}}_lab_destroy() {
    _{{slug}}_ensure_vm || return 0
    section "Clean Up {{LAB_NAME}}"
    if ! confirm "Reset all {{topic}} configuration?"; then info "Cancelled."; return 0; fi
    ssh_exec_show "{{cleanup command}}" "Resetting to defaults"
    success "{{topic}} cleaned up."
    pause
}
```

---

### 4.2 `scripts/theory.sh` — Theory Sections

```bash
#!/usr/bin/env bash
# theory.sh — Educational content: {{LAB_NAME}} theory and diagrams

[[ -n "${_THEORY_LOADED:-}" ]] && return 0
_THEORY_LOADED=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

theory_{{topic_slug}}() {
    section "{{Theory Title}}"
    cat << 'EOF'
  {{Explanation text with ASCII-art diagrams}}
  ┌─────────────────────────────────────────────────────────────┐
  │  {{Diagram Title}}                                          │
  ├─────────────────────────────────────────────────────────────┤
  │  {{ASCII art showing the concept}}                          │
  │  Key points:                                                │
  │  ✓  {{point 1}}                                             │
  │  ✓  {{point 2}}                                             │
  └─────────────────────────────────────────────────────────────┘
EOF
    pause
}
```

---

### 4.3 `demos/demo-{{name}}.sh` — Interactive Demo

```bash
#!/usr/bin/env bash
# demo-{{name}}.sh — {{Demo Title}}
set -euo pipefail
DEMO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DEMO_DIR/demo-common.sh"

demo_{{name}}() {
    demo_ensure_vm || return 0
    demo_header "{{Demo Title}}" "{{One-line description}}"
    demo_cleanup_start

    _next_step
    tutor_step "$STEP_COUNT" "{{Step title}}" \
        "{{SSH command}}" "{{Explanation}}" "{{optional pattern}}" || return 0

    _next_step
    demo_note "{{Educational note}}"
    tutor_step "$STEP_COUNT" "{{Step title}}" "{{command}}" "{{Explanation}}" || return 0

    # ... more steps (10-20 per demo) ...

    echo ""
    echo -e "${BOLD}${GREEN}  ╔══════════════════════════════════════════════════════╗${RESET}"
    echo -e "${BOLD}${GREEN}  ║  {{Demo title}} completed successfully!             ║${RESET}"
    echo -e "${BOLD}${GREEN}  ╚══════════════════════════════════════════════════════╝${RESET}"
    echo ""
    echo -e "  ${CYAN}What we learned:${RESET}"
    echo -e "  - {{Lesson 1}}"
    echo -e "  - {{Lesson 2}}"
    pause
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then demo_{{name}}; fi
```

---

### 4.4 `tests/test-{{name}}.sh` — Automated Test

```bash
#!/usr/bin/env bash
# test-{{name}}.sh — Test {{test_description}}
set -euo pipefail
source "$(dirname "$0")/test-common.sh"

setup_vm
test_start "{{Test Name}}"
cleanup_{{topic}}

info "{{Setting up ...}}"
ssh_exec "{{setup command}}"
assert_ok "{{description}}"

output=$(ssh_exec "{{verify command}}")
assert_contains "$output" "{{expected pattern}}" "{{description}}"

ssh_exec "{{action command}}"
assert_ok "{{description}}"

result=$(ssh_exec "{{check command}}")
assert_contains "$result" "{{expected result}}" "{{description}}"

info "Cleaning up..."
ssh_exec "{{cleanup command}} 2>/dev/null || true"
assert_ok "Cleanup {{topic}}"

test_end
report_results
```

---

### 4.5 `tests/run-all-tests.sh` — Test Runner

```bash
#!/usr/bin/env bash
# run-all-tests.sh — Runner for {{LAB_NAME}} tests
set -euo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$TEST_DIR/.." && pwd)"

source "$PROJECT_DIR/scripts/config.sh"
source "$PROJECT_DIR/scripts/ssh-utils.sh"
source "$PROJECT_DIR/scripts/vm-manager.sh"
source "$PROJECT_DIR/scripts/disk-manager.sh"

pause()   { true; }
confirm() { return 0; }

SKIP_SETUP=false
SKIP_VM_TEARDOWN=false
for arg in "$@"; do
    case "$arg" in
        --skip-setup)       SKIP_SETUP=true ;;
        --skip-vm-teardown) SKIP_VM_TEARDOWN=true ;;
        --debug)            export VM_DEBUG=1 ;;
    esac
done

TESTS=( "test-{{name1}}.sh" "test-{{name2}}.sh" )

declare -A TEST_RESULTS
TOTAL_PASS=0
TOTAL_FAIL=0

if [[ "$SKIP_SETUP" != "true" ]]; then
    section "Setting up VM for test suite"
    ensure_ssh_key
    disk_download_cloud_image
    disk_create_os
    disk_create_all_cloud_init
    disk_create_data
    if (( VM_COUNT > 1 )); then vm_start_all; else vm_start; fi
else
    info "Skipping VM setup (--skip-setup)."
    if ! ssh_check; then error "VM not reachable."; exit 1; fi
fi

section "Running test suite"
for test_file in "${TESTS[@]}"; do
    test_path="$TEST_DIR/$test_file"
    if [[ ! -f "$test_path" ]]; then
        warn "Test not found: $test_file — skipping."
        TEST_RESULTS["$test_file"]="SKIP"; continue
    fi
    echo ""
    echo -e "${BOLD}${BLUE}▶ Running: ${test_file}${RESET}"
    hr
    if bash "$test_path" --skip-setup; then
        TEST_RESULTS["$test_file"]="PASS"
        TOTAL_PASS=$(( TOTAL_PASS + 1 ))
    else
        TEST_RESULTS["$test_file"]="FAIL"
        TOTAL_FAIL=$(( TOTAL_FAIL + 1 ))
    fi
done

if [[ "$SKIP_VM_TEARDOWN" != "true" ]]; then
    section "Tearing down VM"
    if (( VM_COUNT > 1 )); then vm_stop_all || true; else vm_stop || true; fi
fi

echo ""
echo -e "${BOLD}╔══════════════════════════════════════════════════════╗${RESET}"
echo -e "${BOLD}║              TEST SUITE RESULTS                     ║${RESET}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════╝${RESET}"
echo ""
printf "${BOLD}  %-25s %-10s${RESET}\n" "TEST" "RESULT"
hr
for test_file in "${TESTS[@]}"; do
    result="${TEST_RESULTS[$test_file]:-SKIP}"
    case "$result" in PASS) color="$GREEN" ;; FAIL) color="$RED" ;; *) color="$YELLOW" ;; esac
    printf "  %-25s ${color}%-10s${RESET}\n" "$test_file" "$result"
done
hr
echo ""
echo -e "  ${GREEN}Passed: ${TOTAL_PASS}${RESET}  |  ${RED}Failed: ${TOTAL_FAIL}${RESET}  |  Total: $(( TOTAL_PASS + TOTAL_FAIL ))"
echo ""
if [[ "$TOTAL_FAIL" -gt 0 ]]; then
    echo -e "${RED}${BOLD}  SOME TESTS FAILED${RESET}"; exit 1
else
    echo -e "${GREEN}${BOLD}  ALL TESTS PASSED${RESET}"; exit 0
fi
```

---
### 4.6 `{{slug}}-lab.sh` — Main Entry Point

```bash
#!/usr/bin/env bash
# {{slug}}-lab.sh — Main entry point for the {{LAB_NAME}}
# Usage: ./{{slug}}-lab.sh [--debug] [--package] [--package-zip]
# {{BANNER_LINE}}

set -euo pipefail

DO_PACKAGE=""
for arg in "$@"; do
    case "$arg" in
        --debug)       export VM_DEBUG=1 ;;
        --package)     DO_PACKAGE="tar.xz" ;;
        --package-zip) DO_PACKAGE="zip" ;;
    esac
done

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$PROJECT_DIR/scripts/config.sh"
source "$PROJECT_DIR/scripts/disk-manager.sh"
source "$PROJECT_DIR/scripts/vm-manager.sh"
source "$PROJECT_DIR/scripts/ssh-utils.sh"
source "$PROJECT_DIR/scripts/health-monitor.sh"
source "$PROJECT_DIR/scripts/package.sh"
source "$PROJECT_DIR/scripts/theory.sh"
source "$PROJECT_DIR/scripts/{{slug}}-labs.sh"
source "$PROJECT_DIR/demos/demo-common.sh"
# source "$PROJECT_DIR/demos/demo-{{name1}}.sh"
# source "$PROJECT_DIR/demos/demo-{{name2}}.sh"

if [[ -n "$DO_PACKAGE" ]]; then package_lab "$DO_PACKAGE"; exit 0; fi

if vm_is_running; then
    warn "A VM is still running from a previous session (PID: $(<"$PID_FILE"))."
    if confirm "Stop it before continuing?"; then vm_stop; else info "Keeping existing VM running."; fi
fi

show_banner() {
    echo -e "${BOLD}${CYAN}"
    cat << 'EOF'
  ╔══════════════════════════════════════════════════════╗
  ║           {{LAB_NAME}}                               ║
  ║    {{BANNER_LINE}}                                   ║
  ╚══════════════════════════════════════════════════════╝
EOF
    echo -e "${RESET}"
}

menu_main() {
    while true; do
        clear
        show_banner
        echo -e "${BOLD}  Main Menu${RESET}"
        hr
        echo "  1) Setup & Installation"
        echo "  2) Disk Management"
        echo "  3) VM Management"
        echo "  4) {{Topic Category 1}} Labs"
        echo "  5) {{Topic Category 2}} Labs"
        echo "  7) Theory & Documentation"
        echo "  8) Guided Demos (Interactive Tutorials)"
        echo "  P) Package Lab for Distribution"
        echo "  9) Full Reset (destroy everything)"
        echo "  0) Exit"
        hr
        echo ""
        echo -n "  Choose [0-9/P]: "
        read -r choice
        case "$choice" in
            1) menu_setup ;; 2) menu_disks ;; 3) menu_vm ;;
            4) menu_{{topic1}} ;; 5) menu_{{topic2}} ;;
            7) menu_theory ;; 8) menu_demos ;;
            [Pp]) menu_package ;;
            9) full_reset ;; 0) echo ""; info "Goodbye!"; exit 0 ;;
            *) warn "Invalid option." ; sleep 1 ;;
        esac
    done
}

menu_setup() {
    section "Setup & Installation"
    check_dependencies || { pause; return; }
    ensure_ssh_key
    disk_download_cloud_image || { pause; return; }
    disk_create_os || { pause; return; }
    disk_create_all_cloud_init || { pause; return; }
    disk_create_data || { pause; return; }
    disk_list
    echo ""
    if confirm "Start the VM(s) now?"; then
        if (( VM_COUNT > 1 )); then vm_start_all || { pause; return; }
        else vm_start || { pause; return; }; fi
        section "Verifying Guest Packages"
        ssh_exec_show "dpkg -l | grep -E '{{package_grep_pattern}}' | awk '{print \$2, \$3}'" \
            "Checking that {{topic}} tools are installed"
        ssh_exec_show "lsblk -o NAME,SIZE,SERIAL,TYPE" "Block devices inside the VM"
    fi
    success "Setup complete! The lab is ready."
    pause
}

menu_disks() {
    while true; do
        clear; show_banner
        echo -e "${BOLD}  Disk Management${RESET}"; hr
        echo "  1) List all disks"
        echo "  2) Create data disks"
        echo "  3) Delete all data disks"
        echo "  4) Replace a data disk"
        echo "  5) Full disk reset"
        echo "  0) Back"; hr
        echo ""; echo -n "  Choose [0-5]: "; read -r choice
        case "$choice" in
            1) disk_list; pause ;; 2) disk_create_data; pause ;;
            3) disk_delete_all; pause ;;
            4) echo -n "  Disk number [1-${DATA_DISK_COUNT}]: "; read -r num
               if [[ "$num" =~ ^[0-9]+$ ]] && (( num >= 1 && num <= DATA_DISK_COUNT )); then
                   disk_replace "$num"; else warn "Invalid disk number."; fi; pause ;;
            5) disk_reset; pause ;; 0) return ;;
            *) warn "Invalid option."; sleep 1 ;;
        esac
    done
}

menu_vm() {
    while true; do
        clear; show_banner
        echo -e "${BOLD}  VM Management${RESET}"; hr
        if (( VM_COUNT > 1 )); then vm_status_all; else vm_status; fi; hr
        echo "  1) Start VM(s)"
        echo "  2) Stop VM(s)"
        echo "  3) VM Status"
        echo "  4) Open SSH session"
        echo "  5) Start Health-Check"
        echo "  6) Stop Health-Check"
        echo "  7) Show Health-Check Status"
        echo "  0) Back"; hr
        echo ""; echo -n "  Choose [0-7]: "; read -r choice
        case "$choice" in
            1) if (( VM_COUNT > 1 )); then vm_start_all; else vm_start; fi; pause ;;
            2) if (( VM_COUNT > 1 )); then vm_stop_all; else vm_stop; fi; pause ;;
            3) if (( VM_COUNT > 1 )); then vm_status_all; else vm_status; fi; pause ;;
            4) if (( VM_COUNT > 1 )); then
                   echo -n "  Which VM? [1-${VM_COUNT}]: "; read -r vm_num
                   if [[ "$vm_num" =~ ^[0-9]+$ ]] && (( vm_num >= 1 && vm_num <= VM_COUNT )); then
                       vm_ssh "$vm_num"; else warn "Invalid VM number."; fi
               else vm_ssh; fi ;;
            5) health_start; pause ;; 6) health_stop; pause ;; 7) health_show; pause ;;
            0) return ;; *) warn "Invalid option."; sleep 1 ;;
        esac
    done
}

menu_{{topic}}() {
    while true; do
        clear; show_banner
        echo -e "${BOLD}  {{Topic Category}} Labs${RESET}"; hr
        echo "  1) Theory: {{topic overview}}"
        echo "  2) {{Lab 1 title}}"
        echo "  3) {{Lab 2 title}}"
        echo "  4) {{Lab 3 title}}"
        echo "  5) Show Status"
        echo "  6) Clean Up"
        echo "  0) Back"; hr
        echo ""; echo -n "  Choose [0-6]: "; read -r choice
        case "$choice" in
            1) theory_{{topic}} ;; 2) {{slug}}_lab_{{action1}} ;;
            3) {{slug}}_lab_{{action2}} ;; 4) {{slug}}_lab_{{action3}} ;;
            5) {{slug}}_lab_status ;; 6) {{slug}}_lab_destroy ;;
            0) return ;; *) warn "Invalid option."; sleep 1 ;;
        esac
    done
}

menu_theory() {
    while true; do
        clear; show_banner
        echo -e "${BOLD}  Theory & Documentation${RESET}"; hr
        echo "  1) {{Theory topic 1}}"
        echo "  2) {{Theory topic 2}}"
        echo "  0) Back"; hr
        echo ""; echo -n "  Choose: "; read -r choice
        case "$choice" in
            1) theory_{{topic1}} ;; 2) theory_{{topic2}} ;;
            0) return ;; *) warn "Invalid option."; sleep 1 ;;
        esac
    done
}

menu_demos() {
    while true; do
        clear; show_banner
        echo -e "${BOLD}  Guided Demos (Interactive Tutorials)${RESET}"; hr
        echo "  1) {{Demo 1 title}}"
        echo "  2) {{Demo 2 title}}"
        echo "  0) Back"; hr
        echo ""; echo -n "  Choose: "; read -r choice
        case "$choice" in
            1) demo_{{name1}} ;; 2) demo_{{name2}} ;;
            0) return ;; *) warn "Invalid option."; sleep 1 ;;
        esac
    done
}

menu_package() {
    section "Package Lab for Distribution"
    echo "  1) Package as tar.xz (recommended)"
    echo "  2) Package as zip"
    echo "  0) Back"; hr
    echo ""; echo -n "  Choose [0-2]: "; read -r choice
    case "$choice" in
        1) package_lab "tar.xz"; pause ;; 2) package_lab "zip"; pause ;;
        0) return ;; *) warn "Invalid option."; sleep 1 ;;
    esac
}

full_reset() {
    section "Full Reset"
    echo -e "${RED}${BOLD}  WARNING: This will destroy EVERYTHING:${RESET}"
    echo "  - Stop the VM(s) and health-check"
    echo "  - Delete all disk images, cloud-init files, SSH keys, and logs"
    echo ""
    if ! confirm "Are you absolutely sure?"; then info "Cancelled."; pause; return; fi
    health_stop 2>/dev/null || true
    if (( VM_COUNT > 1 )); then vm_stop_all 2>/dev/null || true; else vm_stop 2>/dev/null || true; fi
    rm -f "$DISKS_DIR"/*.qcow2 "$DISKS_DIR"/*.iso "$DISKS_DIR"/*.img
    rm -f "$CLOUD_INIT_DIR"/user-data* "$CLOUD_INIT_DIR"/meta-data*
    rm -f "$SSH_DIR"/vm_key "$SSH_DIR"/vm_key.pub
    rm -f "$LAB_DIR"/vm*.pid "$LAB_DIR"/vm*.sock
    rm -f "$HEALTH_CHECK_PID_FILE" "$LOGS_DIR"/*.log
    success "Full reset complete. Run Setup to start fresh."
    pause
}

menu_main
```

---

### 4.7 `docs/cheatsheet.md` — Cheatsheet Structure

```markdown
# {{LAB_NAME}} Cheat Sheet

Quick reference for all the commands used in this lab.

---

## {{CHEATSHEET_SECTIONS[0]}}

### {{Sub-section}}

\```bash
# {{description}}
{{command}}
\```

---

## Common Patterns

### Full {{Topic}} Setup

\```bash
{{command 1}}
{{command 2}}
{{command 3}}
\```

### Full Cleanup

\```bash
{{cleanup commands}}
\```
```

---

### 4.8 `README.md` — README Structure

```markdown
# {{LAB_NAME}}

{{BANNER_LINE}}

A hands-on lab using QEMU/KVM virtual machines. Safe — never touches your host system.

## Quick Start

\```bash
chmod +x {{slug}}-lab.sh
./{{slug}}-lab.sh
# Choose: 1) Setup & Installation
\```

## Requirements

- Linux host (x86_64), Bash 4+
- ~{{VM_RAM * VM_COUNT + 500}}MB free RAM
- ~15GB free disk space (per VM)
- Packages: `qemu-system-x86 qemu-utils openssh-client cloud-image-utils`

\```bash
sudo apt install qemu-system-x86 qemu-utils openssh-client cloud-image-utils
\```

> **Note:** `sshpass` is no longer required. SSH key auth is used by default.

## Configuration

Create `lab.conf` to override defaults:

\```bash
VM_RAM={{VM_RAM}}
VM_COUNT={{VM_COUNT}}
NETWORK_MODE={{NETWORK_MODE}}    # "user" or "tap-bridge"
CLOUD_IMAGE_FAMILY={{CLOUD_IMAGE_FAMILY}}
ENABLE_HEALTH_CHECK=1
HEALTH_CHECK_INTERVAL={{HEALTH_CHECK_INTERVAL}}
\```

## Multi-VM Support

When `VM_COUNT > 1`, each VM gets its own OS disk, seed ISO, SSH port (2222+n-1), PID file, and unique hostname.

## Distributions

| Family | Image |
|--------|-------|
| `ubuntu-24.04` | Ubuntu 24.04 LTS (default) |
| `debian-12` | Debian 12 Bookworm |
| `fedora-40` | Fedora 40 Cloud |
| `rocky-9` | Rocky Linux 9 |
| `alpine-3.18` | Alpine Linux 3.18 |

## File Injection

Place files in `inject/` — they are injected into `/home/lab/setup/` via cloud-init.
If `inject/setup.sh` exists, it runs automatically on first boot.

> **Warning:** cloud-init user-data has a ~16KB limit.

## Packaging

\```bash
./{{slug}}-lab.sh --package       # tar.xz
./{{slug}}-lab.sh --package-zip   # zip
\```

## Networking Modes

| Mode | Description |
|------|-------------|
| `user` (default) | User-mode networking, SSH via port forwarding |
| `tap-bridge` | TAP devices + bridge, full L2 (requires root) |

## Lab Structure

| Menu Option | Description |
|-------------|-------------|
| 1) Setup | Download VM image, create disks, generate SSH key, boot VM |
| 2) Disk Management | List, create, replace virtual disks |
| 3) VM Management | Start, stop, SSH, health-check |
| 4-6) Labs | Hands-on exercises |
| 7) Theory | Concepts with ASCII diagrams |
| 8) Demos | Step-by-step guided tutorials |
| P) Package | Package lab for distribution |
| 9) Reset | Destroy everything and start fresh |

## Running Tests

\```bash
./tests/run-all-tests.sh
./tests/run-all-tests.sh --skip-setup --skip-vm-teardown
\```
```

---
## Part 5: Conventions Reference

### Source Guards
Every module file (except `config.sh` and the main entry) must start with:
```bash
[[ -n "${_MODULE_NAME_LOADED:-}" ]] && return 0
_MODULE_NAME_LOADED=1
```

### Naming Conventions
| Item | Convention | Example |
|------|-----------|---------|
| Lab function | `{{slug}}_lab_{{action}}()` | `firewall_lab_iptables_basics()` |
| Ensure-VM helper | `_{{slug}}_ensure_vm()` | `_firewall_ensure_vm()` |
| Theory function | `theory_{{topic}}()` | `theory_iptables()` |
| Demo function | `demo_{{name}}()` | `demo_iptables()` |
| Cleanup function | `cleanup_{{topic}}()` | `cleanup_iptables()` |
| Source guard var | `_{{SLUG_UPPER}}_LABS_LOADED` | `_FIREWALL_LABS_LOADED` |
| Per-VM path helper | `_vm_{{resource}}(n)` | `_vm_pid_file(2)` |

### Error Handling
- Every `ssh_exec` in cleanup code must end with `2>/dev/null || true`
- Lab functions: `_ensure_vm || return 0` (return to menu on failure)
- Setup steps: `|| { pause; return; }` (stop setup on failure)

### Color Scheme
| Color | Usage |
|-------|-------|
| `$CYAN` | Section headers, explanations, info |
| `$GREEN` | Success messages, PASS |
| `$RED` | Errors, FAIL |
| `$YELLOW` | Warnings, notes, interactive prompts |
| `$DIM` | Timestamps, horizontal rules, secondary text |
| `$BOLD` | Emphasis, menu headers |

### `local` Keyword Restriction
The `local` keyword **only works inside functions**. Never use `local` at the top level
of a test script or any file that runs at the top level.

### Bash 4+ Requirement
Associative arrays (`declare -A`) require Bash 4+. Used in `config.sh` for:
- `CLOUD_IMAGE_URLS` — maps distro family to download URL
- `DISTRO_SSH_SERVICE` — maps distro family to SSH service name (`ssh` vs `sshd`)
- `DISTRO_PKG_INSTALL` — maps distro family to package install command

### Patterns
```
Lab:   ensure_vm → section → cat heredoc intro → ssh_exec_show steps → success → pause
Demo:  ensure_vm → header → cleanup_start → tutor_step/demo_note loop → summary → pause
Test:  setup_vm → test_start → cleanup → ssh_exec + assertions → test_end → report_results
Menu:  while true; do clear; show_banner; echo title; hr; echo options; read choice; case → done
```

### Multi-VM Convention (E1)
- All VM-aware functions accept optional trailing `vm_num` parameter (default: `1`)
- Per-VM resources: `_vm_pid_file(n)`, `_vm_monitor_sock(n)`, `_vm_ssh_port(n)`, `_vm_os_disk(n)`, `_vm_seed_iso(n)`
- SSH port formula: `2222 + vm_num - 1` (VM 1 = 2222, VM 2 = 2223)
- Convenience: `vm_start_all()`, `vm_stop_all()`, `vm_status_all()` loop over `VM_COUNT`
- When `VM_COUNT=1`, behavior is identical to original single-VM design

### SSH Key Auth Convention (E3)
- `ensure_ssh_key()` generates ed25519 key pair in `.ssh/` if not present
- `_ssh_cmd()` prefers `-i "$VM_SSH_KEY"` when key exists, falls back to sshpass
- Cloud-init uses `ssh_authorized_keys` + `ssh_pwauth: false`
- `sshpass` is no longer a hard dependency

### Health-Check Pattern (E5)
- `health_start()` launches background subshell looping `ssh_check` per VM
- Logs to `$HEALTH_CHECK_LOG`, prints `.`/`X` to stderr
- `health_stop()` kills background PID; `health_show()` tails log
- Disabled by default (`ENABLE_HEALTH_CHECK=0`)

### File Injection Pattern (E7)
- Files in `inject/` are base64-encoded into cloud-init `write_files`
- Target: `$INJECT_TARGET` (default: `/home/lab/setup/`)
- `inject/setup.sh` auto-executed via `runcmd`
- **Warning:** cloud-init user-data ~16KB limit

### Multi-Distro Pattern (E6)
- `CLOUD_IMAGE_FAMILY` selects distro (default: `ubuntu-24.04`)
- `CLOUD_IMAGE_URLS` associative array maps family → URL
- `DISTRO_SSH_SERVICE` maps family → service name
- Cloud image file: `${CLOUD_IMAGE_FAMILY}-cloud.img`

---

## Part 6: Verification Checklist

After the AI generates all files, verify:

### Core Checks
- [ ] **Syntax check:** `bash -n <file>.sh` on every `.sh` file — zero errors
- [ ] **Source guards:** Every module has the double-source guard (except `config.sh` and main entry)
- [ ] **Dependencies sourced:** Each module sources its dependencies
- [ ] **Main entry sources everything:** Sources all modules, demos, health-monitor.sh, package.sh
- [ ] **Menu coverage:** Every lab/theory/demo function is reachable from a menu
- [ ] **Cleanup in demos:** `demo_cleanup_start()` has topic-specific cleanup
- [ ] **Cleanup in tests:** `test-common.sh` has topic-specific `cleanup_*()` functions
- [ ] **Test runner lists all tests:** `run-all-tests.sh` TESTS array has all test files
- [ ] **Packages in cloud-init:** `disk-manager.sh` packages list matches YOUR_TOPIC
- [ ] **Hostname consistent:** Same hostname in user-data and meta-data
- [ ] **No `local` at top level:** No test script uses `local` outside a function
- [ ] **chmod +x:** Main entry and `run-all-tests.sh` marked executable
- [ ] **Full flow test:** Setup → Start VM → Lab → Demo → Tests → Reset

### Enhancement-Specific Checks
- [ ] **E1 Multi-VM:** Per-VM helpers work for n=1..VM_COUNT
- [ ] **E1 Multi-VM:** `vm_start_all()`, `vm_stop_all()`, `vm_status_all()` loop correctly
- [ ] **E1 Multi-VM:** Per-VM hostnames when VM_COUNT > 1
- [ ] **E1 Multi-VM:** SSH port formula: VM 1 = 2222, VM 2 = 2223, etc.
- [ ] **E2 RAM:** Default `VM_RAM=4096`; warning if < 2048
- [ ] **E3 SSH key:** `ensure_ssh_key()` creates ed25519 in `.ssh/`
- [ ] **E3 SSH key:** `_ssh_cmd()` uses key when present, sshpass fallback
- [ ] **E3 SSH key:** Cloud-init uses `ssh_authorized_keys` + `ssh_pwauth: false`
- [ ] **E3 SSH key:** `sshpass` is NOT a hard dependency
- [ ] **E4 Package:** `package_lab()` creates tar.xz/zip excluding generated files
- [ ] **E4 Package:** Menu "P)" and CLI `--package`/`--package-zip` flags
- [ ] **E5 Health-check:** `health_start/stop/show()` work; disabled by default
- [ ] **E5 Health-check:** VM menu options 5/6/7
- [ ] **E6 Multi-distro:** `CLOUD_IMAGE_URLS` with 5+ distros
- [ ] **E6 Multi-distro:** `DISTRO_SSH_SERVICE` correct per distro
- [ ] **E7 File injection:** `inject_list()` + base64 encoding in cloud-init
- [ ] **E7 File injection:** Auto-runs `inject/setup.sh`; warns on >16KB

### Placeholder Token Completeness
- [ ] Every `{{TOKEN}}` in code blocks appears in Part 1 placeholder table
- [ ] Every `{{TOKEN}}` in Part 1 appears in Part 7 YOUR_TOPIC template
- [ ] No unresolved `{{TOKEN}}` remains after substitution

### Backward Compatibility
- [ ] `VM_COUNT=1` produces identical behavior to original design
- [ ] `ENABLE_HEALTH_CHECK=0` — zero side effects
- [ ] `CLOUD_IMAGE_FAMILY=ubuntu-24.04` uses original URL
- [ ] Single-VM aliases (`PID_FILE`, `OS_DISK`, `SEED_ISO`, etc.) still work

---

## Part 7: YOUR_TOPIC — Fill This In

Replace all values below, then give this entire file to an AI.

```yaml
# ── Core Identity ──
LAB_NAME: "{{Your Lab Name}}"
LAB_SLUG: "{{your-slug}}"
BANNER_LINE: "{{One-line description for the banner}}"

# ── VM Configuration ──
VM_RAM: 4096                    # MB — minimum 2048, default 4096
VM_COUNT: 1                     # Number of VMs (1+)
NETWORK_MODE: "user"            # "user" (port forwarding) or "tap-bridge" (L2, needs root)
DATA_DISK_COUNT: 4              # Extra data disks (0 if not needed)
HOSTNAME: "{{your-slug}}-lab"

# ── Distribution ──
CLOUD_IMAGE_FAMILY: "ubuntu-24.04"  # ubuntu-24.04, debian-12, fedora-40, rocky-9, alpine-3.18

# ── Guest Packages (installed via cloud-init) ──
PACKAGES:
  - package1
  - package2
  - package3

# ── Health-Check ──
ENABLE_HEALTH_CHECK: 0          # 0=disabled, 1=enabled
HEALTH_CHECK_INTERVAL: 30       # Seconds between checks

# ── File Injection (optional) ──
INJECT_FILES: []                # e.g., ["setup.sh", "config.yaml"]

# ── Lab Topics (one function per topic) ──
LAB_TOPICS:
  - name: topic-one
    title: "Topic One — Short Description"
    description: "What the student will do"
    key_commands: [command1, command2]
  - name: topic-two
    title: "Topic Two — Short Description"
    description: "What the student will do"
    key_commands: [command3]

# ── Guided Demos ──
DEMOS:
  - name: demo-topic-one
    function: demo_topic_one
    title: "Topic One — Full Walkthrough"
    steps: 15
    scenario: "Brief description"

# ── Automated Tests ──
TESTS:
  - name: test-topic-one
    verifies: "Create, configure, verify, cleanup for topic one"

# ── Theory Sections ──
THEORY_TOPICS:
  - slug: topic_overview
    title: "Topic Overview — Architecture and Concepts"
    key_concepts: [concept1, concept2]

# ── Cheatsheet Sections ──
CHEATSHEET_SECTIONS:
  - "Section 1 — Basic Commands"
  - "Section 2 — Advanced Usage"

# ── Cleanup Commands ──
CLEANUP_COMMANDS:
  - "sudo command1 --reset 2>/dev/null || true"
  - "sudo command2 --flush 2>/dev/null || true"
```

### Example: Firewall Lab

```yaml
LAB_NAME: "Firewall Lab"
LAB_SLUG: "firewall"
BANNER_LINE: "Learn iptables & Wireshark hands-on"

VM_RAM: 4096
VM_COUNT: 2                     # Two VMs for cross-VM traffic testing
NETWORK_MODE: "user"
DATA_DISK_COUNT: 0
HOSTNAME: "firewall-lab"

CLOUD_IMAGE_FAMILY: "ubuntu-24.04"

PACKAGES:
  - iptables
  - iptables-persistent
  - tcpdump
  - tshark
  - wireshark-common
  - nmap
  - netcat-openbsd
  - nginx

ENABLE_HEALTH_CHECK: 1
HEALTH_CHECK_INTERVAL: 30

INJECT_FILES:
  - "setup.sh"                  # Pre-configures nginx with test pages

LAB_TOPICS:
  - name: iptables-basics
    title: "iptables Basics — Chains, Rules, and Policies"
    description: "Create chains, add rules, set policies, verify traffic filtering"
    key_commands:
      - iptables -L -v -n
      - iptables -A INPUT -p tcp --dport 80 -j ACCEPT
      - iptables -P INPUT DROP
  - name: nat-masquerade
    title: "NAT & Masquerading"
    description: "Configure SNAT, DNAT, port forwarding"
    key_commands:
      - iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
      - iptables -t nat -A PREROUTING -p tcp --dport 8080 -j REDIRECT --to-port 80
  - name: tcpdump-capture
    title: "Traffic Capture with tcpdump"
    description: "Capture packets, filter by protocol/port, save to pcap"
    key_commands:
      - tcpdump -i any -n port 80
      - tcpdump -w /tmp/capture.pcap

DEMOS:
  - name: demo-iptables
    function: demo_iptables
    title: "iptables — Chains, Rules, and Policies"
    steps: 16
    scenario: "Start nginx, set DROP policy, add ACCEPT rules, verify, cleanup"
  - name: demo-tcpdump
    function: demo_tcpdump
    title: "tcpdump — Packet Capture & Analysis"
    steps: 12
    scenario: "Capture HTTP traffic, filter, analyze, save to pcap"

TESTS:
  - name: test-iptables-basic
    verifies: "Create rules, verify filtering, flush and restore"
  - name: test-nat-redirect
    verifies: "Set up port redirect, verify, cleanup"

THEORY_TOPICS:
  - slug: iptables_arch
    title: "iptables Architecture — Tables, Chains, and Rules"
    key_concepts:
      - "filter/nat/mangle tables"
      - "INPUT/OUTPUT/FORWARD chains"
      - "Rule matching and target actions"
  - slug: packet_flow
    title: "Packet Flow — How Traffic Traverses iptables"
    key_concepts:
      - "PREROUTING → routing decision → INPUT/FORWARD"
      - "Connection tracking (conntrack)"

CHEATSHEET_SECTIONS:
  - "iptables — Rules and Chains"
  - "tcpdump — Packet Capture"
  - "tshark — CLI Wireshark"
  - "nmap — Port Scanning"

CLEANUP_COMMANDS:
  - "sudo iptables -F 2>/dev/null || true"
  - "sudo iptables -X 2>/dev/null || true"
  - "sudo iptables -t nat -F 2>/dev/null || true"
  - "sudo iptables -P INPUT ACCEPT 2>/dev/null || true"
  - "sudo iptables -P FORWARD ACCEPT 2>/dev/null || true"
  - "sudo iptables -P OUTPUT ACCEPT 2>/dev/null || true"
```
