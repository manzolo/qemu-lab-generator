#!/usr/bin/env bash
# new-lab.sh — Interactive wizard to scaffold a new QEMU lab from the template
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="$SCRIPT_DIR/lab-generator-prompt.md"

# ── Helpers ──────────────────────────────────────────────────────────────────

die()   { printf '\033[1;31mError:\033[0m %s\n' "$1" >&2; exit 1; }
info()  { printf '\033[1;34m==>\033[0m %s\n' "$1" >&2; }

# Prompt with a default value.  Usage: result=$(prompt "Question" "default")
prompt() {
    local question=$1 default=$2 answer
    if [[ -n "$default" ]]; then
        printf '\033[1;33m? \033[0m%s ' "$question [$default]:" >&2
    else
        printf '\033[1;33m? \033[0m%s ' "$question:" >&2
    fi
    read -r answer
    printf '%s' "${answer:-$default}"
}

# Derive a slug from a human name: "Storage RAID Lab" → "storage-raid"
slugify() {
    local s="$1"
    s="${s,,}"                     # lowercase
    s="${s% lab}"                  # strip trailing " lab"
    s="${s// /-}"                  # spaces → hyphens
    s=$(printf '%s' "$s" | tr -cs 'a-z0-9-' '-')  # keep only [a-z0-9-]
    s="${s#-}"; s="${s%-}"         # trim leading/trailing hyphens
    printf '%s' "$s"
}

# ── Pre-flight ───────────────────────────────────────────────────────────────

[[ -f "$TEMPLATE" ]] || die "Template not found: $TEMPLATE"

printf '\n\033[1m  QEMU Lab Generator — New Lab Wizard\033[0m\n\n'

# ── Gather inputs ────────────────────────────────────────────────────────────

LAB_NAME=$(prompt "Lab name (e.g. 'Firewall Lab')" "")
[[ -z "$LAB_NAME" ]] && die "Lab name cannot be empty"

DEFAULT_SLUG=$(slugify "$LAB_NAME")
LAB_SLUG=$(prompt "Lab slug" "$DEFAULT_SLUG")
[[ -z "$LAB_SLUG" ]] && die "Lab slug cannot be empty"

BANNER_LINE=$(prompt "Banner line description" "Hands-on $LAB_NAME")

VM_COUNT=$(prompt "VM count" "1")
DATA_DISK_COUNT=$(prompt "Data disk count" "0")
CLOUD_IMAGE_FAMILY=$(prompt "Distro family" "ubuntu-24.04")
PACKAGES_CSV=$(prompt "Packages (comma-separated, e.g. 'curl,nginx')" "")
ENABLE_HEALTH_CHECK=$(prompt "Enable health-check? (0/1)" "0")

# ── Derived values ───────────────────────────────────────────────────────────

HOSTNAME="${LAB_SLUG}-lab"
HEALTH_CHECK_INTERVAL=30

# Build YAML package list
PACKAGES_YAML=""
if [[ -n "$PACKAGES_CSV" ]]; then
    IFS=',' read -ra PKG_ARRAY <<< "$PACKAGES_CSV"
    for pkg in "${PKG_ARRAY[@]}"; do
        pkg="${pkg#"${pkg%%[![:space:]]*}"}"  # trim leading whitespace
        pkg="${pkg%"${pkg##*[![:space:]]}"}"  # trim trailing whitespace
        [[ -n "$pkg" ]] && PACKAGES_YAML+="  - ${pkg}"$'\n'
    done
fi
# Fallback if empty
if [[ -z "$PACKAGES_YAML" ]]; then
    PACKAGES_YAML="  - # TODO: add packages"$'\n'
fi

# ── Create output directory ─────────────────────────────────────────────────

OUT_DIR="$(dirname "$SCRIPT_DIR")/${LAB_SLUG}-lab"
if [[ -d "$OUT_DIR" ]]; then
    die "Directory already exists: $OUT_DIR"
fi
mkdir -p "$OUT_DIR"
info "Created $OUT_DIR"

# ── Copy template and fill Part 7 ───────────────────────────────────────────

OUT_FILE="$OUT_DIR/lab-generator-prompt.md"
cp "$TEMPLATE" "$OUT_FILE"

# Build the replacement YAML block
YAML_BLOCK=$(cat <<YAMLEOF
\`\`\`yaml
# ── Core Identity ──
LAB_NAME: "${LAB_NAME}"
LAB_SLUG: "${LAB_SLUG}"
BANNER_LINE: "${BANNER_LINE}"

# ── VM Configuration ──
VM_RAM: 4096                    # MB — minimum 2048, default 4096
VM_COUNT: ${VM_COUNT}                     # Number of VMs (1+)
NETWORK_MODE: "user"            # "user" (port forwarding) or "tap-bridge" (L2, needs root)
DATA_DISK_COUNT: ${DATA_DISK_COUNT}              # Extra data disks (0 if not needed)
HOSTNAME: "${HOSTNAME}"

# ── Distribution ──
CLOUD_IMAGE_FAMILY: "${CLOUD_IMAGE_FAMILY}"

# ── Guest Packages (installed via cloud-init) ──
PACKAGES:
${PACKAGES_YAML}
# ── Health-Check ──
ENABLE_HEALTH_CHECK: ${ENABLE_HEALTH_CHECK}          # 0=disabled, 1=enabled
HEALTH_CHECK_INTERVAL: ${HEALTH_CHECK_INTERVAL}       # Seconds between checks

# ── File Injection (optional) ──
INJECT_FILES: []                # e.g., ["setup.sh", "config.yaml"]

# ── Lab Topics (one function per topic) ──
# TODO: Define your lab topics below. Each topic becomes a lab exercise.
LAB_TOPICS:
  - name: topic-one
    title: "Topic One — Short Description"
    description: "What the student will do"
    key_commands: [command1, command2]

# ── Guided Demos ──
# TODO: Define guided demos — interactive step-by-step walkthroughs.
DEMOS:
  - name: demo-topic-one
    function: demo_topic_one
    title: "Topic One — Full Walkthrough"
    steps: 15
    scenario: "Brief description"

# ── Automated Tests ──
# TODO: Define automated tests for each topic.
TESTS:
  - name: test-topic-one
    verifies: "Create, configure, verify, cleanup for topic one"

# ── Theory Sections ──
# TODO: Define theory sections with key concepts.
THEORY_TOPICS:
  - slug: topic_overview
    title: "Topic Overview — Architecture and Concepts"
    key_concepts: [concept1, concept2]

# ── Cheatsheet Sections ──
# TODO: List cheatsheet sections for the quick-reference doc.
CHEATSHEET_SECTIONS:
  - "Section 1 — Basic Commands"
  - "Section 2 — Advanced Usage"

# ── Cleanup Commands ──
# TODO: Commands to reset the VM state between labs.
CLEANUP_COMMANDS:
  - "sudo command1 --reset 2>/dev/null || true"
\`\`\`
YAMLEOF
)

# Replace only the FIRST ```yaml block after "Part 7: YOUR_TOPIC"
awk -v replacement="$YAML_BLOCK" '
    /^## Part 7: YOUR_TOPIC/ { in_part7 = 1 }
    in_part7 && !done && /^```yaml$/ && !in_block { in_block = 1; print replacement; next }
    in_block && /^```$/ { in_block = 0; done = 1; next }
    in_block { next }
    { print }
' "$OUT_FILE" > "$OUT_FILE.tmp" && mv "$OUT_FILE.tmp" "$OUT_FILE"

chmod +x "$OUT_FILE"

# ── Summary ──────────────────────────────────────────────────────────────────

printf '\n\033[1;32mDone!\033[0m Lab scaffolded at:\n'
printf '  %s\n\n' "$OUT_FILE"
printf '\033[1mNext steps:\033[0m\n'
printf '  1. Open \033[1m%s\033[0m\n' "$OUT_FILE"
printf '  2. Go to Part 7 and fill in the sections marked with \033[1;33m# TODO:\033[0m\n'
printf '     - LAB_TOPICS: define your lab exercises\n'
printf '     - DEMOS: guided walkthroughs\n'
printf '     - TESTS: automated test definitions\n'
printf '     - THEORY_TOPICS: conceptual content\n'
printf '     - CHEATSHEET_SECTIONS: quick-reference entries\n'
printf '     - CLEANUP_COMMANDS: VM reset commands\n'
printf '  3. Give the entire file to an AI with:\n'
printf '     \033[1m"Generate a complete QEMU lab project based on this template."\033[0m\n\n'
