#!/usr/bin/env bash
# lo1down v2.3.9 — Clean Android (Termux) wrapper for downr1n-android
# Upstream: edwin170/downr1n, verygenericname/SSHRD_Script, 0x7ff/gaster
# Android Port: Lodas/appleinternals

set -euo pipefail

VERSION="2.3.9"
export LO1DOWN_ACTIVE=1
DEFAULT_DIR="/data/data/com.termux/files/home/downr1n-android"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ -f "$SCRIPT_DIR/downr1n.sh" ]; then
    BASE_DIR="$SCRIPT_DIR"
elif [ -d "$DEFAULT_DIR" ]; then
    BASE_DIR="$DEFAULT_DIR"
else
    BASE_DIR="$SCRIPT_DIR"
fi

LOG_DIR="$BASE_DIR/logs"
DEFAULT_RAMDISK_VER="15.6"
IPROXY_PID_FILE="/tmp/lo1down_iproxy.pid"
USBMUXD_PID_FILE="/tmp/lo1down_usbmuxd.pid"

# Termux-safe TMPDIR (prevents FORTIFY: fclose: null FILE* in futurerestore)
if [ -d "/data/data/com.termux/files/usr/tmp" ]; then
    export TMPDIR="/data/data/com.termux/files/usr/tmp"
else
    export TMPDIR="${TMPDIR:-/tmp}"
fi
mkdir -p "$TMPDIR" /tmp /data/local/tmp/futurerestore "$LOG_DIR" 2>/dev/null || true

# ── Colors (disabled when piped) ──────────────────────────────────────────────
if [ -t 1 ]; then
    C_RESET=$'\033[0m'
    C_BOLD=$'\033[1m'
    C_DIM=$'\033[2m'
    C_CYAN=$'\033[36m'
    C_GREEN=$'\033[32m'
    C_YELLOW=$'\033[33m'
    C_RED=$'\033[31m'
    C_WHITE=$'\033[97m'
else
    C_RESET=""
    C_BOLD=""
    C_DIM=""
    C_CYAN=""
    C_GREEN=""
    C_YELLOW=""
    C_RED=""
    C_WHITE=""
fi

# ── UI Helpers ────────────────────────────────────────────────────────────────
banner() {
    local inner=50
    local border
    border="$(printf '─%.0s' $(seq 1 "$inner"))"
    local l1_plain="  lo1down  v${VERSION} - Android Termux Edition"
    local l2_plain="  LODAS - pocket-ready iOS downgrade utility"
    local p1=$((inner - ${#l1_plain}))
    local p2=$((inner - ${#l2_plain}))
    [ "$p1" -lt 0 ] && p1=0
    [ "$p2" -lt 0 ] && p2=0
    printf "\n"
    printf "  ${C_CYAN}${C_BOLD}╭%s╮${C_RESET}\n" "$border"
    printf "  ${C_CYAN}${C_BOLD}│  lo1down  ${C_DIM}v%s - Android Termux Edition${C_RESET}%*s${C_CYAN}${C_BOLD}│${C_RESET}\n" "$VERSION" "$p1" ""
    printf "  ${C_CYAN}${C_BOLD}│  ${C_WHITE}LODAS${C_DIM} - pocket-ready iOS downgrade utility${C_RESET}%*s${C_CYAN}${C_BOLD}│${C_RESET}\n" "$p2" ""
    printf "  ${C_CYAN}${C_BOLD}╰%s╯${C_RESET}\n" "$border"
    printf "  ${C_DIM}Upstream:${C_RESET} edwin170/downr1n · SSHRD_Script · gaster\n"
    printf "  ${C_DIM}Port by:${C_RESET}  ${C_WHITE}${C_BOLD}Lodas/appleinternals${C_RESET}\n\n"
}

ok()    { printf "  ${C_GREEN}[✓]${C_RESET} %s\n" "$1"; }
info()  { printf "  ${C_CYAN}[*]${C_RESET} %s\n" "$1"; }
warn()  { printf "  ${C_YELLOW}[!]${C_RESET} %s\n" "$1"; }
err()   { printf "  ${C_RED}[✗]${C_RESET} %s\n" "$1" >&2; }
step()  { printf "\n${C_WHITE}${C_BOLD}▸ %s${C_RESET}\n" "$1"; }
hr()    { printf "  ${C_DIM}──────────────────────────────────────────────────${C_RESET}\n"; }

# ── Core Checks & Environment Fixes ───────────────────────────────────────────
ensure_env() {
    if [ -d "/data/data/com.termux/files/usr/tmp" ]; then
    export TMPDIR="/data/data/com.termux/files/usr/tmp"
else
    export TMPDIR="${TMPDIR:-/tmp}"
fi
    mkdir -p "$TMPDIR" /tmp /data/local/tmp/futurerestore "$TMPDIR/futurerestore" "$LOG_DIR" 2>/dev/null || true
}


ensure_zip() {
    local missing=()
    command -v zip >/dev/null 2>&1 || missing+=(zip)
    command -v unzip >/dev/null 2>&1 || missing+=(unzip)
    [ "${#missing[@]}" -eq 0 ] && return 0

    warn "Missing required tool(s): ${missing[*]}"
    if command -v pkg >/dev/null 2>&1; then
        printf "  Install %s now with 'pkg install -y %s'? [Y/n]: " "${missing[*]}" "${missing[*]}"
        local ans=""
        read -r ans || true
        case "${ans:-Y}" in
            n|N|no|NO)
                warn "Continuing without ${missing[*]} (downr1n.sh may fail when repacking IPSW)."
                return 0
                ;;
            *)
                pkg install -y "${missing[@]}" && ok "Installed: ${missing[*]}" || err "Failed to install ${missing[*]} — run: pkg install ${missing[*]}"
                ;;
        esac
    else
        info "Install manually before continuing: pkg install ${missing[*]} (or apt install ${missing[*]})"
    fi
}

ensure_ipsw_lockdir() {
    local ipsw_path="${1:-}"
    [ -n "$ipsw_path" ] || return 0
    local lockdir="${ipsw_path%.ipsw}"
    if [ "$lockdir" != "$ipsw_path" ]; then
        mkdir -p "$lockdir" 2>/dev/null || true
    fi
}

find_futurerestore() {
    local candidates=(
        "$BASE_DIR/../src/futurerestore/build/src/futurerestore"
        "$BASE_DIR/binaries/Linux/futurerestore"
        "$BASE_DIR/futurerestore"
    )
    local c
    for c in "${candidates[@]}"; do
        if [ -x "$c" ]; then
            echo "$c"
            return 0
        fi
    done
    if command -v futurerestore >/dev/null 2>&1; then
        command -v futurerestore
        return 0
    fi
    echo ""
    return 1
}

require_root() {
    if [ "$(id -u)" -ne 0 ]; then
        banner
        err "Root access is required to access USB devices."
        printf "\n  Run inside ${C_BOLD}tsu${C_RESET} (not sudo):\n\n"
        printf "    ${C_CYAN}tsu${C_RESET}\n"
        printf "    ${C_CYAN}cd %s${C_RESET}\n" "$BASE_DIR"
        printf "    ${C_CYAN}./lo1down %s${C_RESET}\n\n" "$*"
        exit 1
    fi
}

# Safely kill exact binary AND any tsu wrapper shell spawning it (never kills self)
kill_iproxy_all() {
    local self="$$"
    local p
    pkill -9 -x "iproxy" 2>/dev/null || true
    for p in $(pgrep -f "binaries/Linux/iproxy" 2>/dev/null || true); do
        if [ "$p" != "$self" ] && [ "$p" != "${BASHPID:-0}" ]; then
            kill -9 "$p" 2>/dev/null || true
        fi
    done
    rm -f "$IPROXY_PID_FILE" 2>/dev/null || true
}

cleanup_procs() {
    local quiet="${1:-0}"
    local killed=0

    if pgrep -x "iproxy" >/dev/null 2>&1 || pgrep -f "binaries/Linux/iproxy" >/dev/null 2>&1; then
        kill_iproxy_all
        killed=1
    fi
    if pgrep -x "gaster" >/dev/null 2>&1; then
        pkill -9 -x "gaster" 2>/dev/null || true
        killed=1
    fi
    rm -f "$IPROXY_PID_FILE"

    if [ "$killed" -eq 1 ] && [ "$quiet" -eq 0 ]; then
        ok "Cleared stale background processes (iproxy / gaster)."
    fi
}

cleanup_all_usb() {
    cleanup_procs 1
    if pgrep -x "usbmuxd" >/dev/null 2>&1; then
        pkill -9 -x "usbmuxd" 2>/dev/null || true
    fi
    rm -f /var/run/usbmuxd /var/run/usbmuxd.pid "$USBMUXD_PID_FILE" 2>/dev/null || true
    ok "Stopped iproxy, usbmuxd, and gaster."
}

stop_tunnel_only() {
    kill_iproxy_all
    pkill -9 -x "usbmuxd" 2>/dev/null || true
    rm -f /var/run/usbmuxd /var/run/usbmuxd.pid "$IPROXY_PID_FILE" "$USBMUXD_PID_FILE" 2>/dev/null || true
    ok "Stopped iproxy and usbmuxd (kept gaster running)."
}

# ── USB Helpers ───────────────────────────────────────────────────────────────
get_usb_pid() {
    local dev
    for dev in /sys/bus/usb/devices/*; do
        [ -f "$dev/idVendor" ] && [ -f "$dev/idProduct" ] || continue
        if [ "$(cat "$dev/idVendor" 2>/dev/null)" = "05ac" ]; then
            cat "$dev/idProduct" 2>/dev/null
            return 0
        fi
    done
    echo ""
}

get_usb_serial() {
    local dev
    for dev in /sys/bus/usb/devices/*; do
        [ -f "$dev/idVendor" ] && [ -f "$dev/serial" ] || continue
        if [ "$(cat "$dev/idVendor" 2>/dev/null)" = "05ac" ]; then
            cat "$dev/serial" 2>/dev/null
            return 0
        fi
    done
    echo ""
}

is_pwnd() {
    local s
    s="$(get_usb_serial)"
    [[ "$s" == *"PWND:["* ]]
}

# ── Auto-fix downr1n.sh for Android/Termux (sudo inside tsu, decrypt hang, etc.)
ensure_downr1n_patches() {
    local dr="$BASE_DIR/downr1n.sh"
    [ -f "$dr" ] || return 0
    write_gaster_decrypt_helper

    local changed=0
    cp -n "$dr" "${dr}.bak" 2>/dev/null || true

    # 0. Block direct execution of downr1n.sh outside ./lo1down
    if ! grep -q 'LO1DOWN_ACTIVE' "$dr" 2>/dev/null; then
        python3 - "$dr" << 'PYEOF' 2>/dev/null || true
import sys
p = sys.argv[1]
lines = open(p, "r", encoding="utf-8", errors="replace").read().splitlines()
guard = [
    '# lo1down-direct-guard',
    'if [ "${LO1DOWN_ACTIVE:-0}" != "1" ]; then',
    '    echo "Error: run this project through ./lo1down (not directly)." >&2',
    '    exit 1',
    'fi',
]
if lines and lines[0].startswith("#!"):
    out = [lines[0]] + guard + lines[1:]
else:
    out = guard + lines
open(p, "w", encoding="utf-8").write("\n".join(out) + "\n")
PYEOF
        changed=1
        ok "Patched downr1n.sh: blocked direct runs outside ./lo1down."
    fi

    # 1. Remove `sudo -u $SUDO_USER` (breaks in Termux tsu with "Error: Unknown user")
    if grep -q 'sudo -u \$SUDO_USER' "$dr" 2>/dev/null; then
        sed -i 's/sudo -u \$SUDO_USER \\//g' "$dr"
        sed -i 's/sudo -u \$SUDO_USER//g' "$dr"
        changed=1
        ok "Patched downr1n.sh: removed sudo -u \$SUDO_USER (Termux tsu compatible)."
    fi

    # 2. Ensure `curl` calls don't fail silently on transient timeouts
    if grep -q 'api\.ipsw\.me/v2\.1/firmwares\.json' "$dr" 2>/dev/null && ! grep -q 'lo1down-curl-v1' "$dr" 2>/dev/null; then
        sed -i 's/curl -s/curl -4 -fL --retry 3 --connect-timeout 15/g' "$dr"
        changed=1
    fi

    # 3. Wrap gaster decrypt calls with clean silent helper + post-PATCH force-kill
    if ! grep -q 'lo1down-retry-v3' "$dr" 2>/dev/null && grep -q 'gaster decrypt.*work/iBSS\.dec' "$dr" 2>/dev/null; then
        python3 - "$dr" << 'PYEOF' 2>/dev/null || true
import re, sys
p = sys.argv[1]
txt = open(p, encoding="utf-8").read()
def wrap(line, target):
    m = re.search(r'"\$dir"/gaster decrypt (.*?) ' + re.escape(target), line)
    if not m:
        return line
    indent = line[:len(line) - len(line.lstrip())]
    inp = m.group(1)
    return (
        f'{indent}# lo1down-retry-v3\n'
        f'{indent}[ -s {target} ] || bash "$PWD/.lo1down_gaster_dec.sh" "$dir/gaster" {inp} {target} "logs/gaster-decrypt.log"'
    )
out = []
for line in txt.splitlines():
    if '# lo1down-retry-v2' in line:
        continue
    if 'gaster decrypt' in line and 'work/iBSS.dec' in line:
        line = wrap(line, 'work/iBSS.dec')
    elif 'gaster decrypt' in line and 'work/iBEC.dec' in line:
        line = wrap(line, 'work/iBEC.dec')
    out.append(line)
open(p, "w", encoding="utf-8").write("\n".join(out) + "\n")
PYEOF
        changed=1
        ok "Patched downr1n.sh: enabled clean gaster decrypt guard (lo1down-retry-v3)."
    fi

    if [ "$changed" -eq 0 ]; then
        return 0
    fi
}

# ── Helper for gaster decrypt hang on Android/Termux ──────────────────────────
write_gaster_decrypt_helper() {
    local helper="$BASE_DIR/.lo1down_gaster_dec.sh"
    cat > "$helper" << 'HELPER'
#!/usr/bin/env bash
set -u
GASTER_BIN="$1"
INPUT="$2"
OUTPUT="$3"
LOG_FILE="${4:-logs/gaster-decrypt.log}"
mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || true

TTY_OUT="/dev/tty"
[ -w "$TTY_OUT" ] || TTY_OUT="/dev/null"
NAME="$(basename "$OUTPUT")"

say() { printf "  %s\n" "$1" >"$TTY_OUT"; }

[ -s "$OUTPUT" ] && exit 0

run_once() {
    local max_wait="$1"
    local log_tmp="${LOG_FILE}.tmp"
    : > "$log_tmp"
    "$GASTER_BIN" decrypt "$INPUT" "$OUTPUT" >"$log_tmp" 2>&1 </dev/null &
    local gp=$!
    local ticks=0
    local patch_seen=0
    local patch_ticks=0

    while kill -0 "$gp" 2>/dev/null; do
        if [ -s "$OUTPUT" ]; then
            sleep 0.3
            kill -9 "$gp" 2>/dev/null || true
            wait "$gp" 2>/dev/null || true
            cat "$log_tmp" >> "$LOG_FILE" 2>/dev/null || true
            rm -f "$log_tmp"
            return 0
        fi
        if [ "$patch_seen" -eq 0 ] && grep -q "Stage: PATCH" "$log_tmp" 2>/dev/null; then
            if grep -A1 "Stage: PATCH" "$log_tmp" 2>/dev/null | grep -q "ret: true"; then
                patch_seen=1
                patch_ticks=0
                say "[*] PWND ready — restarting gaster cleanly..."
            fi
        fi
        if [ "$patch_seen" -eq 1 ]; then
            patch_ticks=$((patch_ticks + 1))
            if [ "$patch_ticks" -ge 4 ]; then
                kill -9 "$gp" 2>/dev/null || true
                wait "$gp" 2>/dev/null || true
                cat "$log_tmp" >> "$LOG_FILE" 2>/dev/null || true
                rm -f "$log_tmp"
                return 2
            fi
        fi
        ticks=$((ticks + 1))
        if [ "$ticks" -ge $((max_wait * 2)) ]; then
            kill -9 "$gp" 2>/dev/null || true
            wait "$gp" 2>/dev/null || true
            cat "$log_tmp" >> "$LOG_FILE" 2>/dev/null || true
            rm -f "$log_tmp"
            return 1
        fi
        sleep 0.5
    done
    wait "$gp" 2>/dev/null || true
    cat "$log_tmp" >> "$LOG_FILE" 2>/dev/null || true
    rm -f "$log_tmp"
    [ -s "$OUTPUT" ] && return 0 || return 1
}

say "[*] Decrypting $NAME..."
run_once 25
rc=$?
if [ "$rc" -eq 0 ] && [ -s "$OUTPUT" ]; then
    say "[✓] Created $OUTPUT"
    exit 0
fi

sleep 1
run_once 15
rc=$?
if [ "$rc" -eq 0 ] && [ -s "$OUTPUT" ]; then
    say "[✓] Created $OUTPUT"
    exit 0
fi

say "[!] Failed to create $OUTPUT (see $LOG_FILE)"
exit 1
HELPER
    chmod +x "$helper"
}

# ── Auto-decrypt iBSS / iBEC if missing ───────────────────────────────────────
ensure_decrypted_boot_files() {
    local gaster_bin=""
    local patcher_bin="$BASE_DIR/binaries/Linux/iBoot64Patcher"
    local img4_bin="$BASE_DIR/binaries/Linux/img4"

    if [ -x "$BASE_DIR/gaster/gaster" ]; then
        gaster_bin="$BASE_DIR/gaster/gaster"
    elif [ -x "$BASE_DIR/binaries/Linux/gaster" ]; then
        gaster_bin="$BASE_DIR/binaries/Linux/gaster"
    else
        warn "gaster binary not found — cannot auto-decrypt iBSS/iBEC."
        return 1
    fi

    local ibss_im4p iboot_im4p
    ibss_im4p="$(find "$BASE_DIR/work" -maxdepth 1 -name 'iBSS*.im4p' 2>/dev/null | head -n 1 || true)"
    iboot_im4p="$(find "$BASE_DIR/work" -maxdepth 1 -name 'iBoot*.im4p' 2>/dev/null | head -n 1 || true)"

    if [ -n "$ibss_im4p" ] && [ ! -s "$BASE_DIR/work/iBSS.dec" ]; then
        info "Auto-decrypting $(basename "$ibss_im4p") -> work/iBSS.dec..."
        sleep 1
        local rc=0
        if command -v timeout >/dev/null 2>&1; then
            timeout 20 "$gaster_bin" decrypt "$ibss_im4p" "$BASE_DIR/work/iBSS.dec" || rc=$?
        else
            "$gaster_bin" decrypt "$ibss_im4p" "$BASE_DIR/work/iBSS.dec" || rc=$?
        fi
        if [ "$rc" -eq 0 ] && [ -s "$BASE_DIR/work/iBSS.dec" ]; then
            ok "Created work/iBSS.dec automatically."
        else
            warn "Auto-decrypt for iBSS failed (rc=$rc) — check USB connection."
            return 1
        fi
    fi

    if [ -n "$iboot_im4p" ] && [ ! -s "$BASE_DIR/work/iBEC.dec" ]; then
        info "Auto-decrypting $(basename "$iboot_im4p") -> work/iBEC.dec..."
        sleep 1
        local rc=0
        if command -v timeout >/dev/null 2>&1; then
            timeout 20 "$gaster_bin" decrypt "$iboot_im4p" "$BASE_DIR/work/iBEC.dec" || rc=$?
        else
            "$gaster_bin" decrypt "$iboot_im4p" "$BASE_DIR/work/iBEC.dec" || rc=$?
        fi
        if [ "$rc" -eq 0 ] && [ -s "$BASE_DIR/work/iBEC.dec" ]; then
            ok "Created work/iBEC.dec automatically."
        else
            warn "Auto-decrypt for iBEC failed (rc=$rc) — check USB connection."
            return 1
        fi
    fi

    if [ -s "$BASE_DIR/work/IM4M" ] && [ -x "$patcher_bin" ] && [ -x "$img4_bin" ]; then
        local serial cpid_tag ibec_type
        serial="$(get_usb_serial)"
        ibec_type="ibec"
        if [[ "$serial" == *"CPID:801"* ]]; then
            ibec_type="ibss"
        fi
        cpid_tag="-v wdt=-1"
        if [[ "$serial" == *"CPID:8960"* || "$serial" == *"CPID:7000"* || "$serial" == *"CPID:7001"* ]]; then
            cpid_tag="-v wdt=-1 -restore"
        fi

        if [ -s "$BASE_DIR/work/iBSS.dec" ] && [ ! -s "$BASE_DIR/work/iBSS.img4" ]; then
            info "Building work/iBSS.img4..."
            if "$patcher_bin" "$BASE_DIR/work/iBSS.dec" "$BASE_DIR/work/iBSS.patched" -n >/dev/null 2>&1 && \
               "$img4_bin" -i "$BASE_DIR/work/iBSS.patched" -o "$BASE_DIR/work/iBSS.img4" -M "$BASE_DIR/work/IM4M" -A -T ibss >/dev/null 2>&1; then
                ok "Created work/iBSS.img4 automatically."
            else
                warn "Could not build work/iBSS.img4 automatically."
            fi
        fi

        if [ -s "$BASE_DIR/work/iBEC.dec" ] && [ ! -s "$BASE_DIR/work/iBEC.img4" ]; then
            info "Building work/iBEC.img4 (tag: $ibec_type)..."
            if "$patcher_bin" "$BASE_DIR/work/iBEC.dec" "$BASE_DIR/work/iBEC.patched" -b "$cpid_tag" -n >/dev/null 2>&1 && \
               "$img4_bin" -i "$BASE_DIR/work/iBEC.patched" -o "$BASE_DIR/work/iBEC.img4" -M "$BASE_DIR/work/IM4M" -A -T "$ibec_type" >/dev/null 2>&1; then
                ok "Created work/iBEC.img4 automatically."
            else
                warn "Could not build work/iBEC.img4 automatically."
            fi
        fi
    fi

    return 0
}

# ── USB Tunnel & On-Device Banner ─────────────────────────────────────────────
start_usb_tunnel() {
    local quiet="${1:-0}"
    local iproxy_bin="$BASE_DIR/binaries/Linux/iproxy"

    if [ "$quiet" -eq 0 ]; then
        step "Starting automatic USB tunnel (usbmuxd + port 2222)"
    fi

    pkill -9 -x "iproxy" 2>/dev/null || true
    if command -v usbmuxd >/dev/null 2>&1; then
        pkill -9 -x "usbmuxd" 2>/dev/null || true
        rm -f /var/run/usbmuxd /var/run/usbmuxd.pid 2>/dev/null || true
        sleep 1
        mkdir -p "$LOG_DIR"
        nohup usbmuxd -f >"$LOG_DIR/usbmuxd.log" 2>&1 </dev/null &
        echo $! > "$USBMUXD_PID_FILE"
        disown $! 2>/dev/null || true
        sleep 2
        if pgrep -x "usbmuxd" >/dev/null 2>&1; then
            if [ "$quiet" -eq 0 ]; then ok "usbmuxd started automatically."; fi
        else
            if [ "$quiet" -eq 0 ]; then warn "usbmuxd exited early (check logs/usbmuxd.log)."; fi
        fi
    else
        if [ "$quiet" -eq 0 ]; then warn "usbmuxd binary not found in PATH — skipping restart."; fi
    fi

    if [ -x "$iproxy_bin" ]; then
        mkdir -p "$LOG_DIR"
        nohup "$iproxy_bin" 2222 22 >"$LOG_DIR/iproxy.log" 2>&1 </dev/null &
        echo $! > "$IPROXY_PID_FILE"
        disown $! 2>/dev/null || true
        sleep 1
        if pgrep -x "iproxy" >/dev/null 2>&1; then
            if [ "$quiet" -eq 0 ]; then ok "USB SSH tunnel ready on localhost:2222."; fi
        else
            if [ "$quiet" -eq 0 ]; then warn "iproxy did not stay running (check logs/iproxy.log)."; fi
        fi
    else
        if [ "$quiet" -eq 0 ]; then warn "Missing iproxy binary at binaries/Linux/iproxy."; fi
    fi

    return 0
}

print_lodas_on_device() {
    local sshpass_bin="$BASE_DIR/binaries/Linux/sshpass"
    local ssh_opts="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -p 2222"
    local cmd_prefix=""

    if [ -x "$sshpass_bin" ]; then
        cmd_prefix="$sshpass_bin -p alpine"
    elif command -v sshpass >/dev/null 2>&1; then
        cmd_prefix="sshpass -p alpine"
    else
        return 1
    fi

    # shellcheck disable=SC2086
    $cmd_prefix ssh $ssh_opts root@localhost 'sh -c "cat > /dev/console 2>/dev/null || cat > /dev/tty0 2>/dev/null"' << 'LODAS' >/dev/null 2>&1

==================================================

  ##       #####   #####     ###    #####
  ##      ##   ##  ##  ##   ## ##  ##
  ##      ##   ##  ##  ##  ##   ##  #####
  ##      ##   ##  ##  ##  #######      ##
  ######   #####   #####   ##   ##  #####

        Lodas/appleinternals · lo1down
          SSH Ramdisk Connected OK

==================================================

LODAS
}

# ── Guides & Summaries ────────────────────────────────────────────────────────
show_dfu_guide() {
    step "How to enter DFU mode"
    hr
    printf "  ${C_BOLD}iPhone 7 / 7 Plus (A10):${C_RESET}\n"
    printf "    1. Connect the USB cable to your Android device.\n"
    printf "    2. Hold ${C_CYAN}Side (Power) + Volume Down${C_RESET} for 8–10 seconds.\n"
    printf "    3. Release ${C_CYAN}Side${C_RESET}, keep holding ${C_CYAN}Volume Down${C_RESET} for 5 seconds.\n"
    printf "    4. Screen must stay ${C_BOLD}completely black${C_RESET}.\n\n"
    printf "  ${C_BOLD}iPhone 6s / SE (1st gen) & older:${C_RESET}\n"
    printf "    1. Hold ${C_CYAN}Power + Home${C_RESET} for 8 seconds.\n"
    printf "    2. Release ${C_CYAN}Power${C_RESET}, keep holding ${C_CYAN}Home${C_RESET} for 5 seconds.\n"
    hr
}

show_ssh_done_box() {
    printf "\n"
    hr
    ok "SSH prep stage finished — moving to Recovery mode."
    info "Don't worry: nothing on your iPhone has been erased yet."
    info "Your work/ files are saved; follow the on-screen prompt if asked."
    hr
}

show_work_summary() {
    step "Prepared files in work/"
    hr
    local f found=0
    for f in iBSS.img4 iBEC.img4 iBSS.dec iBEC.dec krnl.im4p rdsk.im4p IM4M; do
        if [ -f "$BASE_DIR/work/$f" ]; then
            ok "$f ($(du -h "$BASE_DIR/work/$f" | awk '{print $1}'))"
            found=1
        fi
    done
    if [ "$found" -eq 0 ]; then
        warn "No prepared files found in work/ yet."
    fi
    hr
}

# ── DFU & PWND Check ──────────────────────────────────────────────────────────
wait_for_dfu_and_pwn() {
    step "Checking USB / DFU status"

    local pid
    pid="$(get_usb_pid)"

    if [ -z "$pid" ]; then
        warn "No Apple device detected on USB."
        show_dfu_guide
        info "Waiting for DFU mode (05ac:1227)... Press Ctrl+C to cancel."
        while [ "$(get_usb_pid)" != "1227" ]; do
            sleep 1
        done
    elif [ "$pid" = "1281" ]; then
        warn "Device is in Recovery mode (05ac:1281), not DFU."
        show_dfu_guide
        info "Waiting for DFU mode (05ac:1227)... Press Ctrl+C to cancel."
        while [ "$(get_usb_pid)" != "1227" ]; do
            sleep 1
        done
    elif [ "$pid" = "12a8" ]; then
        warn "Device is booted into normal iOS (05ac:12a8), not DFU."
        show_dfu_guide
        info "Waiting for DFU mode (05ac:1227)... Press Ctrl+C to cancel."
        while [ "$(get_usb_pid)" != "1227" ]; do
            sleep 1
        done
    fi

    ok "Device detected in DFU mode (05ac:1227)."

    if is_pwnd; then
        ok "Device is already in PWND:[checkm8] mode."
        return 0
    fi

    local gaster_bin=""
    if [ -x "$BASE_DIR/gaster/gaster" ]; then
        gaster_bin="$BASE_DIR/gaster/gaster"
    elif [ -x "$BASE_DIR/binaries/Linux/gaster" ]; then
        gaster_bin="$BASE_DIR/binaries/Linux/gaster"
    else
        err "gaster binary not found in gaster/ or binaries/Linux/."
        exit 1
    fi

    info "Switching DFU → PWND mode (timeout: 20s)..."
    mkdir -p "$LOG_DIR"
    local glog="$LOG_DIR/gaster-$(date +%Y%m%d-%H%M%S).log"

    "$gaster_bin" pwn >"$glog" 2>&1 &
    local gpid=$!

    local elapsed=0
    while [ "$elapsed" -lt 20 ]; do
        if is_pwnd; then
            kill "$gpid" 2>/dev/null || true
            wait "$gpid" 2>/dev/null || true
            ok "PWND:[checkm8] achieved."
            return 0
        fi
        if [ "$(get_usb_pid)" != "1227" ]; then
            kill "$gpid" 2>/dev/null || true
            wait "$gpid" 2>/dev/null || true
            warn "Device left DFU mode during setup."
            break
        fi
        sleep 1
        elapsed=$((elapsed + 1))
    done

    kill "$gpid" 2>/dev/null || true
    wait "$gpid" 2>/dev/null || true

    echo ""
    err "Your iPhone IS in DFU, but it did NOT switch to PWND mode."
    hr
    printf "  ${C_YELLOW}Quick fix:${C_RESET}\n"
    printf "    1. ${C_BOLD}Unplug and replug${C_RESET} the USB cable (fresh DFU, black screen).\n"
    printf "    2. Re-run this command.\n"
    printf "  ${C_DIM}Full log: %s${C_RESET}\n" "$glog"
    hr
    exit 1
}

# ── Helper: Download firmwares.json reliably ──────────────────────────────────
ensure_ipsw_download() {
    local ipsw_path="${1:-}"
    [ -n "$ipsw_path" ] && [ -f "$ipsw_path" ] && return 0

    mkdir -p "$BASE_DIR/ipsw"
    local found_ipsw
    found_ipsw="$(find "$BASE_DIR/ipsw" -maxdepth 1 -name '*.ipsw' 2>/dev/null | head -n 1 || true)"
    if [ -n "$found_ipsw" ]; then
        ok "Detected IPSW: ${found_ipsw#$BASE_DIR/}"
        return 0
    fi

    warn "No .ipsw found in ipsw/."
    printf "  You can paste a direct IPSW URL (from ipsw.me) or press Enter to skip: "
    local url=""
    read -r url || true
    if [ -n "$url" ]; then
        local fname
        fname="$(basename "${url%%\?*}")"
        info "Downloading $fname (IPv4 + retry)..."
        if curl -4 -fL --retry 3 --connect-timeout 20 -o "$BASE_DIR/ipsw/$fname" "$url"; then
            ok "Downloaded ipsw/$fname"
        else
            err "Download failed. Check your connection or download manually into ipsw/."
            return 1
        fi
    fi
    return 0
}

# ── Pre-fetch firmwares.json (prevents CURLcode=28 on slow/flaky Wi-Fi) ───────
prefetch_firmwares_json() {
    local dst="/tmp/firmwares.json"
    if [ -s "$dst" ] && [ "$(find "$dst" -mmin -60 2>/dev/null | wc -l)" -gt 0 ]; then
        return 0
    fi
    if command -v curl >/dev/null 2>&1; then
        info "Pre-fetching firmwares.json (IPv4 + auto-retry)..."
        if curl -4 -fL --retry 5 --retry-delay 2 --connect-timeout 20 --max-time 180             -o "${dst}.tmp" "https://api.ipsw.me/v2.1/firmwares.json/condensed" 2>/dev/null; then
            mv -f "${dst}.tmp" "$dst"
            ok "Cached /tmp/firmwares.json."
        else
            rm -f "${dst}.tmp" 2>/dev/null || true
            warn "Could not pre-fetch firmwares.json (futurerestore will retry on its own)."
        fi
    fi
}

# ── Ensure krnl.im4p uses LZSS (LZFSE triggers "Kernelcache image not valid") ──
check_krnl_compression() {
    local krnl="$BASE_DIR/work/krnl.im4p"
    [ -f "$krnl" ] || return 0
    if command -v python3 >/dev/null 2>&1; then
        local comp
        comp="$(python3 -m pyimg4 im4p info -i "$krnl" 2>/dev/null | awk -F': ' '/Data compression type/{print $2}' | tr -d '[:space:]' || true)"
        if [ "$comp" = "LZFSE" ] && [ -s "$BASE_DIR/work/krnl.im4p.bak" ]; then
            warn "work/krnl.im4p is LZFSE (can trigger 'Kernelcache image not valid')."
            info "Restoring LZSS backup work/krnl.im4p.bak -> work/krnl.im4p..."
            cp -f "$BASE_DIR/work/krnl.im4p" "$BASE_DIR/work/krnl.im4p.lzfse"
            cp -f "$BASE_DIR/work/krnl.im4p.bak" "$BASE_DIR/work/krnl.im4p"
            ok "Switched work/krnl.im4p back to LZSS."
        fi
    fi
}

# ── Status Command ────────────────────────────────────────────────────────────
cmd_status() {
    banner
    step "Current USB & Process Status"
    hr

    local pid serial
    pid="$(get_usb_pid)"
    serial="$(get_usb_serial)"
    if [ -z "$pid" ]; then
        warn "USB: No Apple device connected."
    elif [ "$pid" = "1227" ]; then
        if [[ "$serial" == *"PWND:["* ]]; then
            ok "USB: DFU mode (05ac:1227) · PWND:[checkm8]"
        else
            warn "USB: DFU mode (05ac:1227) · waiting for PWND"
        fi
    elif [ "$pid" = "1281" ]; then
        info "USB: Recovery mode (05ac:1281)"
    elif [ "$pid" = "12a8" ]; then
        info "USB: Normal iOS mode (05ac:12a8)"
    else
        info "USB: Apple device (05ac:$pid)"
    fi

    if pgrep -x "usbmuxd" >/dev/null 2>&1; then
        ok "usbmuxd: running"
    else
        info "usbmuxd: stopped"
    fi

    if pgrep -x "iproxy" >/dev/null 2>&1; then
        ok "iproxy (2222→22): running"
    else
        info "iproxy (2222→22): stopped"
    fi

    local fr_bin
    fr_bin="$(find_futurerestore || true)"
    if [ -n "$fr_bin" ]; then
        ok "futurerestore: $fr_bin"
    else
        warn "futurerestore: not found"
    fi

    show_work_summary
}

# ── Self-Diagnostics ──────────────────────────────────────────────────────────
cmd_doctor() {
    ensure_env
    banner
    step "System & Project Diagnostics"
    hr

    local issues=0

    if [ "$(id -u)" -eq 0 ]; then
        ok "Running as root (tsu)."
    else
        err "Not running as root. Run 'tsu' first (not sudo)."
        issues=$((issues + 1))
    fi

    if [ -d "$BASE_DIR" ]; then
        ok "Project folder: $BASE_DIR"
    else
        err "Project folder missing: $BASE_DIR"
        issues=$((issues + 1))
    fi

    ok "TMPDIR: $TMPDIR"

    if pgrep -x "iproxy" >/dev/null 2>&1; then
        warn "iproxy is running (will auto-reset on launch, or run: ./lo1down clean)"
    else
        ok "Port 2222 check: clear."
    fi

    if command -v usbmuxd >/dev/null 2>&1; then
        ok "Found: usbmuxd (auto-managed by lo1down)"
    else
        warn "usbmuxd not found in PATH."
    fi

    local dep
    for dep in zip unzip; do
        if command -v "$dep" >/dev/null 2>&1; then
            ok "Found: $dep"
        else
            err "Missing: $dep (run: pkg install $dep)"
            issues=$((issues + 1))
        fi
    done

    local fr_bin
    fr_bin="$(find_futurerestore || true)"
    if [ -n "$fr_bin" ]; then
        ok "Found: futurerestore ($fr_bin)"
    else
        warn "futurerestore binary not found."
        issues=$((issues + 1))
    fi

    local bin
    for bin in \
        "$BASE_DIR/downr1n.sh" \
        "$BASE_DIR/ramdisk/sshrd.sh" \
        "$BASE_DIR/ramdisk/Linux/img4" \
        "$BASE_DIR/ramdisk/Linux/irecovery" \
        "$BASE_DIR/binaries/Linux/iproxy"; do
        if [ -e "$bin" ]; then
            ok "Found: ${bin#$BASE_DIR/}"
        else
            err "Missing: ${bin#$BASE_DIR/}"
            issues=$((issues + 1))
        fi
    done

    local boot_count=0
    if [ -d "$BASE_DIR/ramdisk/boot" ]; then
        boot_count=$(find "$BASE_DIR/ramdisk/boot" -name "*.img4" 2>/dev/null | wc -l)
    fi
    if [ "$boot_count" -ge 7 ]; then
        ok "Built ramdisk images found ($boot_count .img4 files)."
    else
        warn "Ramdisk not built yet. Run: ${C_CYAN}./lo1down ramdisk ${DEFAULT_RAMDISK_VER}${C_RESET}"
    fi

    if compgen -G "$BASE_DIR/ipsw/*.ipsw" >/dev/null 2>&1; then
        ok "IPSW found in ipsw/."
    else
        warn "No .ipsw file found in ipsw/."
    fi

    if [ -f "$BASE_DIR/downr1n.sh" ] && grep -q 'sudo -u \$SUDO_USER' "$BASE_DIR/downr1n.sh" 2>/dev/null; then
        warn "downr1n.sh still has 'sudo -u \$SUDO_USER' (will auto-patch on launch)."
    else
        ok "downr1n.sh Termux root check: clean."
    fi

    hr
    if [ "$issues" -eq 0 ]; then
        ok "Diagnostics passed with no critical issues."
    else
        warn "Found $issues item(s) to check above."
    fi
    echo ""
}

# ── Auto-patch ramdisk/sshrd.sh for Android/Termux (fat kernel, AMFI, hfsplus untar)
ensure_sshrd_amfi_patch() {
    local ver="${1:-$DEFAULT_RAMDISK_VER}"
    local sshrd="$BASE_DIR/ramdisk/sshrd.sh"
    [ -f "$sshrd" ] || return 0

    local changed=0
    cp -n "$sshrd" "${sshrd}.bak" 2>/dev/null || true

    # 1. Replace `hfsplus untar` with `tar -xf && hfsplus addall` (hfsplus untar fails silently on Android)
    if grep -q 'hfsplus work/ramdisk\.dmg untar other/ramdisk\.tar' "$sshrd" 2>/dev/null; then
        python3 - "$sshrd" << 'PYEOF' 2>/dev/null || true
import sys
from pathlib import Path
f = Path(sys.argv[1])
t = f.read_text(encoding="utf-8")
old = '"$oscheck"/hfsplus work/ramdisk.dmg untar other/ramdisk.tar > /dev/null'
new = 'rm -rf work/rdsk_extract && mkdir -p work/rdsk_extract && tar -xf other/ramdisk.tar -C work/rdsk_extract && "$oscheck"/hfsplus work/ramdisk.dmg addall work/rdsk_extract'
if old in t:
    f.write_text(t.replace(old, new, 1), encoding="utf-8")
PYEOF
        ok "Patched ramdisk/sshrd.sh: replaced hfsplus untar with tar + addall (Android fix)."
        changed=1
    fi

    # 2. Ensure 28-byte fat-header strip/restore surrounds Kernel64Patcher (prevents segfault on fat macho)
    if ! grep -q 'kc\.fat' "$sshrd" 2>/dev/null && grep -q 'Kernel64Patcher work/kcache\.raw work/kcache\.patched' "$sshrd" 2>/dev/null; then
        python3 - "$sshrd" << 'PYEOF' 2>/dev/null || true
import re, sys
from pathlib import Path
f = Path(sys.argv[1])
t = f.read_text(encoding="utf-8")
strip = "python3 -c 'import struct; p="work/kcache.raw"; d=open(p,"rb").read(); d[:4]==b"\xca\xfe\xba\xbe" and (open("work/kc.fat","wb").write(d[:28]), open(p,"wb").write(d[28:]))'"
restore = "python3 -c 'import os; os.path.exists("work/kc.fat") and (lambda h: [open(x,"wb").write(h+open(x,"rb").read()) for x in ("work/kcache.raw","work/kcache.patched")])(open("work/kc.fat","rb").read())'"
t2 = re.sub(
    r'^.*Kernel64Patcher work/kcache\.raw work/kcache\.patched.*$',
    lambda m: strip + "\n" + m.group(0) + "\n" + restore,
    t,
    count=1,
    flags=re.M,
)
if t2 != t:
    f.write_text(t2, encoding="utf-8")
PYEOF
        ok "Patched ramdisk/sshrd.sh: added fat-header strip/restore around Kernel64Patcher."
        changed=1
    fi

    # 3. For iOS 15+, add -p (AMFIInitializeLocalSigningPublicKey) if missing
    case "$ver" in
        15.*|16.*)
            if grep -qE 'Kernel64Patcher work/kcache\.raw work/kcache\.patched -a[[:space:]]*$' "$sshrd" 2>/dev/null; then
                sed -i 's#Kernel64Patcher work/kcache\.raw work/kcache\.patched -a[[:space:]]*$#Kernel64Patcher work/kcache.raw work/kcache.patched -a -p#' "$sshrd"
                ok "Patched ramdisk/sshrd.sh: added -p (AMFIInitializeLocalSigningPublicKey) for iOS $ver."
                changed=1
            fi
            ;;
    esac

    [ "$changed" -eq 0 ] || true
}

# ── Auto-verify & fix AMFI patch in ramdisk kernelcache.img4 ──────────────────
# On Android/Linux, sshrd.sh's `img4 -P kc.bpatch -J` can silently leave the
# kernelcache unpatched, causing:
#   AMFI: '/usr/local/bin/restored_external': Unrecoverable CT signature issue
# This verifies via Kernel64Patcher + kerneldiff and re-wraps directly if needed.
ensure_ramdisk_kernel_patched() {
    local img4_bin="$BASE_DIR/ramdisk/Linux/img4"
    local kp_bin="$BASE_DIR/ramdisk/Linux/Kernel64Patcher"
    local kd_bin="$BASE_DIR/ramdisk/Linux/kerneldiff"
    local im4m="$BASE_DIR/ramdisk/work/IM4M"

    [ -x "$img4_bin" ] && [ -x "$kp_bin" ] && [ -x "$kd_bin" ] || return 0
    [ -d "$BASE_DIR/ramdisk/boot" ] || return 0

    local kc_img4
    kc_img4="$(find "$BASE_DIR/ramdisk/boot" -name "kernelcache.img4" 2>/dev/null | head -n 1 || true)"
    [ -n "$kc_img4" ] && [ -s "$kc_img4" ] || return 0

    info "Verifying ramdisk AMFI patch ($(basename "$kc_img4"))..."
    local tmp_im4m="/tmp/lo1down_rd_im4m"
    rm -f "$tmp_im4m"

    # IMPORTANT: always prefer the ramdisk's OWN IM4M (never $BASE_DIR/work/IM4M, which belongs to target iOS!)
    if [ -s "$im4m" ]; then
        cp -f "$im4m" "$tmp_im4m"
    elif [ -x "$img4_bin" ]; then
        "$img4_bin" -i "$kc_img4" -m "$tmp_im4m" >/dev/null 2>&1 || true
    fi
    if [ ! -s "$tmp_im4m" ] && command -v python3 >/dev/null 2>&1; then
        python3 - "$kc_img4" "$tmp_im4m" << 'PYEOF' 2>/dev/null || true
import sys, pyimg4
raw = open(sys.argv[1], "rb").read()
img = pyimg4.IMG4(raw)
m = getattr(img, "im4m", None)
if m is not None:
    open(sys.argv[2], "wb").write(m.output().data)
PYEOF
    fi
    if [ ! -s "$tmp_im4m" ]; then
        warn "Could not extract ramdisk's own IM4M (skipping auto-patch)."
        return 0
    fi

    local kc_in="/tmp/lo1down_kc_in.raw"
    local kc_out="/tmp/lo1down_kc_out.raw"
    local kc_diff="/tmp/lo1down_kc.bpatch"
    rm -f "$kc_in" "$kc_out" "$kc_diff"

    "$img4_bin" -i "$kc_img4" -o "$kc_in" >/dev/null 2>&1 || return 0
    "$kp_bin" "$kc_in" "$kc_out" -a -p >/dev/null 2>&1 || { rm -f "$kc_in" "$kc_out"; return 0; }
    "$kd_bin" "$kc_in" "$kc_out" "$kc_diff" >/dev/null 2>&1 || true

    if [ -s "$kc_diff" ]; then
        warn "Ramdisk kernelcache.img4 was unpatched — applying bpatch safely..."
        cp -n "$kc_img4" "${kc_img4}.orig" 2>/dev/null || true

        # Apply patch via img4 -P -J using the ramdisk's OWN IM4M (don't fail solely on img4 exit code!)
        rm -f "${kc_img4}.new"
        "$img4_bin" -i "$kc_img4" -o "${kc_img4}.new" -M "$tmp_im4m" -P "$kc_diff" -J >/dev/null 2>&1 || true
        if [ -s "${kc_img4}.new" ]; then
            local verify_raw="/tmp/lo1down_kc_chk.raw"
            local verify_out="/tmp/lo1down_kc_chk_out.raw"
            local verify_diff="/tmp/lo1down_kc_chk.bpatch"
            rm -f "$verify_raw" "$verify_out" "$verify_diff"
            "$img4_bin" -i "${kc_img4}.new" -o "$verify_raw" >/dev/null 2>&1 || true
            "$kp_bin" "$verify_raw" "$verify_out" -a -p >/dev/null 2>&1 || true
            "$kd_bin" "$verify_raw" "$verify_out" "$verify_diff" >/dev/null 2>&1 || true
            if [ -s "$verify_raw" ] && [ ! -s "$verify_diff" ]; then
                mv -f "${kc_img4}.new" "$kc_img4"
                ok "Ramdisk kernelcache.img4 patched & verified (AMFI bypassed)."
                rm -f "$verify_raw" "$verify_out" "$verify_diff"
                rm -f "$kc_in" "$kc_out" "$kc_diff" "$tmp_im4m"
                return 0
            fi
            rm -f "$verify_raw" "$verify_out" "$verify_diff" "${kc_img4}.new"
        fi

        warn "img4 -P did not produce a verified patched image — using direct LZSS repack..."
        local kc_im4p="/tmp/lo1down_kc.im4p"
        if command -v python3 >/dev/null 2>&1 &&            python3 -m pyimg4 im4p create -i "$kc_out" -o "$kc_im4p" -f rkrn --lzss >/dev/null 2>&1 &&            python3 -m pyimg4 img4 create -p "$kc_im4p" -m "$tmp_im4m" -o "${kc_img4}.new" >/dev/null 2>&1 &&            [ -s "${kc_img4}.new" ]; then
            mv -f "${kc_img4}.new" "$kc_img4"
            ok "Ramdisk kernelcache.img4 patched & re-wrapped (LZSS, AMFI bypassed)."
        else
            rm -f "${kc_img4}.new"
            warn "Could not patch ramdisk kernelcache safely — keeping original."
        fi
        rm -f "$kc_im4p"
    else
        ok "Ramdisk kernelcache.img4 AMFI patch verified."
    fi

    rm -f "$kc_in" "$kc_out" "$kc_diff" "$tmp_im4m"
}

# ── Build Ramdisk Command ─────────────────────────────────────────────────────
cmd_ramdisk() {
    local ver="${1:-$DEFAULT_RAMDISK_VER}"
    local skip_banner="${2:-0}"
    require_root "ramdisk $ver"
    ensure_env
    if [ "$skip_banner" -eq 0 ]; then
        banner
    fi
    cleanup_procs

    # Ensure device is in DFU + PWND BEFORE running sshrd.sh (avoids silent hang!)
    wait_for_dfu_and_pwn

    step "Preparing SSH Ramdisk (iOS $ver)"
    local log_file="$LOG_DIR/ramdisk-${ver}-$(date +%Y%m%d-%H%M%S).log"
    : > "$log_file"

    if [ ! -f "$BASE_DIR/ramdisk/sshrd.sh" ]; then
        err "Missing ramdisk/sshrd.sh."
        return 1
    fi

    chmod +x "$BASE_DIR/ramdisk/sshrd.sh"
    ensure_sshrd_amfi_patch "$ver"
    info "Keep your iPhone in DFU — building ramdisk (2–4 min on slow Wi-Fi)..."
    info "Log: logs/$(basename "$log_file")"
    hr

    # Watchdog: warn loudly if sshrd.sh stays silent (0-byte log) for >25s instead of hanging quietly
    (
        sleep 25
        if [ -f "$log_file" ] && [ ! -s "$log_file" ]; then
            printf "\n"
            warn "sshrd.sh hasn't printed anything for 25s (possible USB or network wait)."
            info "Check USB cable (black DFU screen) and internet connection, or press Ctrl+C."
        fi
    ) &
    local wd_pid=$!

    local rc=0
    (
        cd "$BASE_DIR/ramdisk"
        if command -v stdbuf >/dev/null 2>&1; then
            stdbuf -oL -eL ./sshrd.sh "$ver" 2>&1 | tee "$log_file"
        else
            ./sshrd.sh "$ver" 2>&1 | tee "$log_file"
        fi
    ) || rc=$?

    kill "$wd_pid" 2>/dev/null || true
    wait "$wd_pid" 2>/dev/null || true
    cd "$BASE_DIR"

    if [ "$rc" -eq 0 ]; then
        ok "Ramdisk build step finished."
        ensure_ramdisk_kernel_patched
    else
        err "Ramdisk build failed (exit $rc). Check log: logs/$(basename "$log_file")"
        return "$rc"
    fi
}

# ── Auto SSH Helper ───────────────────────────────────────────────────────────
cmd_ssh() {
    require_root "ssh"
    ensure_env
    banner
    start_usb_tunnel

    step "Connecting to SSH ramdisk (localhost:2222)"
    if print_lodas_on_device; then
        ok "LODAS banner displayed on iPhone screen!"
    else
        warn "Could not draw banner yet (make sure the SSH ramdisk is booted)."
    fi

    local sshpass_bin="$BASE_DIR/binaries/Linux/sshpass"
    local ssh_opts="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -p 2222"

    if [ -x "$sshpass_bin" ]; then
        # shellcheck disable=SC2086
        exec "$sshpass_bin" -p alpine ssh $ssh_opts root@localhost
    elif command -v sshpass >/dev/null 2>&1; then
        # shellcheck disable=SC2086
        exec sshpass -p alpine ssh $ssh_opts root@localhost
    else
        info "Password when prompted: alpine"
        # shellcheck disable=SC2086
        exec ssh $ssh_opts root@localhost
    fi
}

# ── Local DFU -> Recovery Handoff (avoids dead api.m1sta.xyz) ─────────────────
find_irecovery() {
    local c
    for c in         "$BASE_DIR/binaries/Linux/irecovery"         "$BASE_DIR/ramdisk/Linux/irecovery"         "$(command -v irecovery 2>/dev/null || true)"; do
        if [ -n "$c" ] && [ -x "$c" ]; then
            echo "$c"
            return 0
        fi
    done
    return 1
}

PWN_REC_MARKER="/tmp/lo1down_pwn_recovery_ready"

boot_to_recovery_if_needed() {
    if [ "$(get_usb_pid)" = "1281" ] && [ -f "$PWN_REC_MARKER" ]; then
        return 0
    fi
    [ "$(get_usb_pid)" != "1227" ] && return 0

    local ibss="$BASE_DIR/work/iBSS.img4"
    local ibec="$BASE_DIR/work/iBEC.img4"
    [ -s "$ibss" ] && [ -s "$ibec" ] || return 0

    local irec
    irec="$(find_irecovery || true)"
    [ -n "$irec" ] || return 0

    info "Sending local iBSS/iBEC from work/ to enter Recovery mode (05ac:1281)..."
    "$irec" -f "$ibss" 2>&1 | grep -v "Unable to connect to device" | sed 's/^/    /' || true
    sleep 1
    if [ "$(get_usb_pid)" = "1227" ]; then
        "$irec" -f "$ibec" 2>&1 | grep -v "Unable to connect to device" | sed 's/^/    /' || true
        sleep 1
        "$irec" -c go 2>&1 | grep -v "Unable to connect to device" | sed 's/^/    /' || true
    fi
    info "Bootloader handoff sent — waiting for Recovery mode (05ac:1281)..."

    local i=0
    while [ "$i" -lt 8 ]; do
        if [ "$(get_usb_pid)" = "1281" ]; then
            : > "$PWN_REC_MARKER"
            ok "Device entered custom Recovery mode (05ac:1281)."
            return 0
        fi
        sleep 1
        i=$((i + 1))
    done

    printf "\n  \033[1;33m>>> Unplug and replug the USB cable now so Android detects Recovery mode (05ac:1281) <<<\033[0m\n\n"
    info "Waiting for 05ac:1281 (up to 120s)..."

    local w=0
    while [ "$w" -lt 120 ]; do
        if [ "$(get_usb_pid)" = "1281" ]; then
            : > "$PWN_REC_MARKER"
            ok "Device detected in Recovery mode (05ac:1281) — continuing automatically!"
            sleep 2
            return 0
        fi
        sleep 1
        w=$((w + 1))
    done

    warn "Timed out waiting for Recovery mode (05ac:1281)."
    return 1
}

# ── Standalone Restore Command (uses safe flags, TMPDIR, lockdir, LZSS) ───────
cmd_restore() {
    local target_ver="${1:-}"
    local ipsw_path="${2:-}"
    local extra_flag="${3:-}"

    require_root "restore $target_ver ${ipsw_path:-}"
    ensure_env
    banner

    local fr_bin
    fr_bin="$(find_futurerestore || true)"
    if [ -z "$fr_bin" ]; then
        err "futurerestore binary not found."
        exit 1
    fi

    if [ -z "$ipsw_path" ]; then
        ipsw_path="$(find "$BASE_DIR/ipsw" -maxdepth 1 -name '*.ipsw' 2>/dev/null | head -n 1 || true)"
    fi
    if [ -z "$ipsw_path" ] || [ ! -f "$ipsw_path" ]; then
        err "Missing valid .ipsw file. Pass it as the second argument or place it in ipsw/."
        exit 1
    fi

    local blob=""
    if [ -n "$target_ver" ]; then
        blob="$(find "$BASE_DIR/blobs" -maxdepth 1 -name "*${target_ver}*.shsh2" 2>/dev/null | head -n 1 || true)"
    else
        blob="$(find "$BASE_DIR/blobs" -maxdepth 1 -name "*.shsh2" 2>/dev/null | head -n 1 || true)"
    fi
    if [ -z "$blob" ] || [ ! -f "$blob" ]; then
        err "No matching .shsh2 blob found in blobs/."
        exit 1
    fi

    ensure_ipsw_lockdir "$ipsw_path"
    check_krnl_compression

    # Remove stale SEP files if user asked for fresh SEP download
    if [ "$extra_flag" = "--fresh-sep" ]; then
        rm -f "$TMPDIR/futurerestore/sep.im4p" "$TMPDIR/futurerestore/sepManifest.plist"
        info "Cleared cached SEP files for a fresh download."
    fi

    step "Launching futurerestore"
    info "Binary: $fr_bin"
    info "Blob:   ${blob#$BASE_DIR/}"
    info "IPSW:   ${ipsw_path#$BASE_DIR/}"
    info "TMPDIR: $TMPDIR"
    hr

    if [ "$extra_flag" = "--pwn-recovery" ]; then
        : > "$PWN_REC_MARKER"
    fi

    if [ "$(get_usb_pid)" = "1281" ] && [ ! -f "$PWN_REC_MARKER" ]; then
        warn "Device is in plain Recovery mode (05ac:1281) without custom bootloader handoff."
        info "Put it into DFU mode (05ac:1227) so lo1down can run PWND -> custom iBSS/iBEC -> Recovery."
        info "(Or pass --pwn-recovery if you already booted custom iBSS/iBEC manually.)"
        wait_for_dfu_and_pwn
    elif [ "$(get_usb_pid)" != "1281" ]; then
        rm -f "$PWN_REC_MARKER"
        wait_for_dfu_and_pwn
    fi

    boot_to_recovery_if_needed || true

    local fr_args=(-d -t "$blob" --use-pwndfu --skip-blob --rdsk "$BASE_DIR/work/rdsk.im4p" --rkrn "$BASE_DIR/work/krnl.im4p" --latest-sep --latest-baseband)
    if [ "$(get_usb_pid)" = "1281" ]; then
        info "Device already in Recovery mode — adding --no-ibss."
        fr_args=(-d -t "$blob" --use-pwndfu --no-ibss --skip-blob --rdsk "$BASE_DIR/work/rdsk.im4p" --rkrn "$BASE_DIR/work/krnl.im4p" --latest-sep --latest-baseband)
    fi

    prefetch_firmwares_json

    cd "$BASE_DIR"
    local rlog="$LOG_DIR/restore-$(date +%Y%m%d-%H%M%S).log"
    local rc=0
    local used_no_ibss=0
    [[ " ${fr_args[*]} " == *" --no-ibss "* ]] && used_no_ibss=1

    info "Restore log: logs/$(basename "$rlog")"
    set +e
    if command -v stdbuf >/dev/null 2>&1; then
        stdbuf -oL -eL "$fr_bin" "${fr_args[@]}" "$ipsw_path" 2>&1 | tee "$rlog"
    else
        "$fr_bin" "${fr_args[@]}" "$ipsw_path" 2>&1 | tee "$rlog"
    fi
    rc="${PIPESTATUS[0]}"
    set -e

    # Retry 1: transient network / CURLcode=28 timeout (works cleanly on 2nd attempt)
    if [ "$rc" -ne 0 ] && grep -qE "CURLcode=28|failed to download file|Could not resolve host|Connection timed out" "$rlog" 2>/dev/null; then
        warn "Download timed out on attempt 1 (slow/flaky network) — retrying automatically..."
        prefetch_firmwares_json
        sleep 2
        set +e
        if command -v stdbuf >/dev/null 2>&1; then
            stdbuf -oL -eL "$fr_bin" "${fr_args[@]}" "$ipsw_path" 2>&1 | tee -a "$rlog"
        else
            "$fr_bin" "${fr_args[@]}" "$ipsw_path" 2>&1 | tee -a "$rlog"
        fi
        rc="${PIPESTATUS[0]}"
        set -e
    fi

    # Wait for Recovery mode (05ac:1281) after pass 1 (with replug prompt if Android hub stalls)
    if [ "$used_no_ibss" -eq 0 ] && { [ "$rc" -ne 0 ] || ! grep -q "Sending RestoreKernelCache" "$rlog" 2>/dev/null; }; then
        local wait_i=0
        while [ "$wait_i" -lt 8 ]; do
            [ "$(get_usb_pid)" = "1281" ] && break
            sleep 1
            wait_i=$((wait_i + 1))
        done
        if [ "$(get_usb_pid)" != "1281" ]; then
            printf "\n  \033[1;33m>>> Unplug and replug the USB cable now so Android detects Recovery mode (05ac:1281) <<<\033[0m\n\n"
            info "Waiting for 05ac:1281 (up to 120s)..."
            local w=0
            while [ "$w" -lt 120 ]; do
                [ "$(get_usb_pid)" = "1281" ] && break
                sleep 1
                w=$((w + 1))
            done
        fi
    fi

    # Retry 2: auto-add --no-ibss once device is in Recovery mode (05ac:1281)
    if [ "$used_no_ibss" -eq 0 ] && [ "$(get_usb_pid)" = "1281" ] && { [ "$rc" -ne 0 ] || ! grep -q "Sending RestoreKernelCache" "$rlog" 2>/dev/null; }; then
        warn "Device is now in Recovery mode (05ac:1281) — retrying automatically with --no-ibss..."
        fr_args=(-d -t "$blob" --use-pwndfu --no-ibss --skip-blob --rdsk "$BASE_DIR/work/rdsk.im4p" --rkrn "$BASE_DIR/work/krnl.im4p" --latest-sep --latest-baseband)
        sleep 1
        set +e
        if command -v stdbuf >/dev/null 2>&1; then
            stdbuf -oL -eL "$fr_bin" "${fr_args[@]}" "$ipsw_path" 2>&1 | tee -a "$rlog"
        else
            "$fr_bin" "${fr_args[@]}" "$ipsw_path" 2>&1 | tee -a "$rlog"
        fi
        rc="${PIPESTATUS[0]}"
        set -e
    fi

    rm -f "$PWN_REC_MARKER"
    if [ "$rc" -ne 0 ]; then
        warn "futurerestore exited with code $rc (log: logs/$(basename "$rlog"))."
    fi
    return "$rc"
}

# ── Clean Compact Output Filter ───────────────────────────────────────────────
filter_downr1n_output() {
    local lodas_sent=0
    local ssh_done_shown=0
    local ssh_wait_shown=0
    local devices_wait_shown=0
    local mount_shown=0
    local decrypt_phase=0
    local usb_released_ui=0
    local usb_reconnect_shown=0

    while IFS= read -r line || [ -n "$line" ]; do
        line="${line//unable to initialize usb spec/}"
        [ -z "$line" ] && continue

        case "$line" in
            "+ "*|"++ "*|"*** "*|"** WARNING:"*|"** This session"*|"** The server"*)
                if [[ "$line" == *"gaster decrypt"* ]] && [ "$decrypt_phase" -eq 0 ]; then
                    decrypt_phase=1
                    info "Preparing boot files (decrypt stage started)..."
                fi
                continue
                ;;
        esac

        if [[ "$line" == *"Waiting for the ramdisk to finish booting"* ]]; then
            [ "$ssh_wait_shown" -eq 1 ] && continue
            ssh_wait_shown=1
            info "Waiting for SSH connection..."
            continue
        fi
        if [[ "$line" == *"Waiting for devices"* ]]; then
            [ "$devices_wait_shown" -eq 1 ] && continue
            devices_wait_shown=1
            info "Checking connected device & preparing IPSW..."
            continue
        fi
        if [[ "$line" == *"Mounting filesystems"* ]]; then
            [ "$mount_shown" -eq 1 ] && continue
            mount_shown=1
            info "Mounting filesystems..."
            continue
        fi

        if [ "$lodas_sent" -eq 0 ] && [ ! -f /tmp/lo1down_lodas_sent ] && [[ "$line" == *"connected"* || "$line" == *"the version that the device"* ]]; then
            if print_lodas_on_device; then
                lodas_sent=1
                : > /tmp/lo1down_lodas_sent
                ok "SSH connected — LODAS banner displayed on iPhone screen!"
            fi
        fi

        if [ "$ssh_done_shown" -eq 0 ] && [[ "$line" == *"Reboot into recovery"* ]]; then
            ssh_done_shown=1
            info "Rebooting into Recovery mode — waiting 10 seconds..."
            sleep 10
            show_ssh_done_box
        fi

        if [[ "$line" == *"Device entered DFU"* || "$line" == *"Finished moving the boot files"* ]]; then
            if [ "$usb_released_ui" -eq 0 ]; then
                usb_released_ui=1
                stop_tunnel_only
            fi
        fi

        if [[ "$line" == *"Press any key when ready for DFU mode"* ]]; then
            printf "\n"
            show_dfu_guide
            info "Once your iPhone is ALREADY in DFU mode (black screen), press ${C_CYAN}Enter${C_RESET}."
            hr
            continue
        fi

        if [[ "$line" == *"ERROR: Unable to connect to device"* ]]; then
            if [ "$usb_reconnect_shown" -eq 0 ]; then
                usb_reconnect_shown=1
                info "Waiting for device USB reconnect..."
            fi
            continue
        fi

        if [[ "$line" == *"Error: Unknown user:"* ]]; then
            warn "Detected sudo-inside-tsu error from downr1n.sh — lo1down will run restore directly without sudo."
            continue
        fi

        case "$line" in
            *"Get ready"*|*"Release side button"*|*"Release power button"*|*"keep holding volume down"*|*"keep holding home button"*|*"To get into DFU mode"*)
                continue
                ;;
        esac

        if printf '%s\n' "$line" | grep -qE \
            '^\[\*\]|^\[\+\]|^\[-\]|^\[!\]|^\[/\]|^ERROR|^WARNING|^Detected|^Replug|100\.0%|Mounting|Reboot|connected|Invalid|Address already|yes or no|we found|enter|Enter|the version that the device|Got extract|Finished moving|Decrypthing|Found device|Sending|PWND'; then
            printf "  %s\n" "$line"
        fi
    done

    if [ "$decrypt_phase" -eq 1 ]; then
        printf "\n"
        ok "Prep / decrypt phase finished."
        show_work_summary
    fi
}

# ── Downgrade Command (Full Auto Pipeline) ────────────────────────────────────
work_ready_for_version() {
    local target_ver="$1"
    [ -n "$target_ver" ] || return 1
    [ -s "$BASE_DIR/work/iBSS.img4" ] || return 1
    [ -s "$BASE_DIR/work/iBEC.img4" ] || return 1
    [ -s "$BASE_DIR/work/rdsk.im4p" ] || return 1
    [ -s "$BASE_DIR/work/krnl.im4p" ] || return 1
    [ -s "$BASE_DIR/work/IM4M" ] || return 1
    [ -s "$BASE_DIR/work/BuildManifest.plist" ] || return 1

    local blob
    blob="$(find "$BASE_DIR/blobs" -maxdepth 1 -name "*${target_ver}*.shsh2" 2>/dev/null | head -n 1 || true)"
    [ -n "$blob" ] && [ -s "$blob" ] || return 1

    local manifest_ver
    manifest_ver="$(python3 - "$BASE_DIR/work/BuildManifest.plist" << 'PYEOF' 2>/dev/null || true
import plistlib, sys
with open(sys.argv[1], "rb") as f:
    d = plistlib.load(f)
print(d.get("ProductVersion", ""))
PYEOF
)"
    [ "$manifest_ver" = "$target_ver" ] || return 1
    return 0
}

cmd_downgrade() {
    local target_ver="${1:-}"
    local ipsw_path="${2:-}"
    local debug_flag="${3:-}"

    if [ -z "$target_ver" ]; then
        banner
        err "Missing target iOS version."
        printf "\n  Example:\n"
        printf "    ${C_CYAN}./lo1down dg 14.8 ipsw/your_firmware.ipsw${C_RESET}\n\n"
        exit 1
    fi

    require_root "dg $target_ver ${ipsw_path:-} ${debug_flag:-}"
    ensure_env
    banner
    cleanup_procs

    ensure_zip
    ensure_ipsw_download "$ipsw_path" || true
    if [ -z "$ipsw_path" ]; then
        ipsw_path="$(find "$BASE_DIR/ipsw" -maxdepth 1 -name '*.ipsw' 2>/dev/null | head -n 1 || true)"
    fi
    ensure_ipsw_lockdir "$ipsw_path"

    if [ "$debug_flag" != "--rebuild" ] && work_ready_for_version "$target_ver"; then
        ok "Prepared files for iOS $target_ver already exist in work/ + blobs/ — skipping SSH ramdisk!"
        info "Pass --rebuild as the 3rd arg if you want to regenerate work/ from scratch."
        cmd_restore "$target_ver" "$ipsw_path"
        return $?
    fi

    local boot_count=0
    if [ -d "$BASE_DIR/ramdisk/boot" ]; then
        boot_count=$(find "$BASE_DIR/ramdisk/boot" -name "*.img4" 2>/dev/null | wc -l)
    fi
    if [ "$boot_count" -lt 7 ]; then
        warn "No built SSH ramdisk found — building iOS $DEFAULT_RAMDISK_VER ramdisk automatically..."
        cmd_ramdisk "$DEFAULT_RAMDISK_VER" 1
    fi

    wait_for_dfu_and_pwn
    cleanup_procs 1
    rm -f /tmp/lo1down_lodas_sent

    ensure_ramdisk_kernel_patched
    ensure_downr1n_patches
    check_krnl_compression

    step "Launching automated downr1n ($target_ver)"
    local log_file="$LOG_DIR/downgrade-${target_ver}-$(date +%Y%m%d-%H%M%S).log"
    info "Full verbose log: logs/$(basename "$log_file")"
    hr

    cd "$BASE_DIR"
    local args=(--downgrade "$target_ver")
    [ -n "$ipsw_path" ] && args+=("$ipsw_path")

    (
        local tunnel_restarted=0
        local usb_released=0
        local decrypt_stall_sec=0
        local last_size=0
        local cur_size=0
        local warned_stall=0

        while sleep 2; do
            [ -f "$log_file" ] || continue

            if [ "$tunnel_restarted" -eq 0 ] && grep -q "Waiting for the ramdisk to finish booting" "$log_file" 2>/dev/null; then
                local serial_now
                serial_now="$(get_usb_serial)"
                if [[ "$serial_now" == *"ramdisk tool"* || "$serial_now" == *"SSHRD_Script"* ]]; then
                    tunnel_restarted=1
                    sleep 1
                    printf "\n"
                    info "iPhone ramdisk detected on USB — starting fresh usbmuxd + port 2222..."
                    start_usb_tunnel 1
                    ok "USB tunnel ready (localhost:2222)."
                    for _ in $(seq 1 12); do
                        [ -f /tmp/lo1down_lodas_sent ] && break
                        if print_lodas_on_device; then
                            : > /tmp/lo1down_lodas_sent
                            break
                        fi
                        sleep 1
                    done
                fi
            fi

            if [ "$usb_released" -eq 0 ] && grep -qE "Device entered DFU|Finished moving the boot files|Decrypthing ibss" "$log_file" 2>/dev/null; then
                usb_released=1
                kill_iproxy_all
                pkill -9 -x "usbmuxd" 2>/dev/null || true
                rm -f /var/run/usbmuxd /var/run/usbmuxd.pid "$IPROXY_PID_FILE" "$USBMUXD_PID_FILE" 2>/dev/null || true
            fi

            cur_size=$(wc -c < "$log_file" 2>/dev/null || echo 0)
            if grep -qE "gaster decrypt|Decrypthing ibss" "$log_file" 2>/dev/null; then
                if [ "$cur_size" -eq "$last_size" ]; then
                    decrypt_stall_sec=$((decrypt_stall_sec + 2))
                else
                    decrypt_stall_sec=0
                fi

                if [ "$decrypt_stall_sec" -ge 90 ] && [ "$warned_stall" -eq 0 ]; then
                    warned_stall=1
                    printf "\n"
                    hr
                    ok "Prep checkpoint reached (decrypt stage paused as expected)."
                    info "Stopping hung helper cleanly and running auto-decrypt..."
                    pkill -9 -x "gaster" 2>/dev/null || true
                    pkill -9 -f "./downr1n.sh" 2>/dev/null || true
                    sleep 1
                    ensure_decrypted_boot_files || true
                    show_work_summary
                    hr
                    break
                fi
            fi
            last_size="$cur_size"
        done
    ) &
    local watcher_pid=$!

    if [ "$debug_flag" = "--debug" ] || [ "$debug_flag" = "--verbose" ]; then
        args+=(--debug)
        ./downr1n.sh "${args[@]}" 2>&1 | tee "$log_file" || true
    else
        ./downr1n.sh "${args[@]}" 2>&1 | tee "$log_file" | filter_downr1n_output || true
    fi

    kill "$watcher_pid" 2>/dev/null || true
    wait "$watcher_pid" 2>/dev/null || true

    # Auto-complete iBSS/iBEC if still in DFU
    if [ -d "$BASE_DIR/work" ] && [ "$(get_usb_pid)" = "1227" ]; then
        if [ ! -s "$BASE_DIR/work/iBSS.dec" ] || [ ! -s "$BASE_DIR/work/iBEC.dec" ] || \
           [ ! -s "$BASE_DIR/work/iBSS.img4" ] || [ ! -s "$BASE_DIR/work/iBEC.img4" ]; then
            ensure_decrypted_boot_files || true
            show_work_summary
        fi
    fi

    # If downr1n failed at its internal sudo futurerestore step, offer/run clean restore automatically
    if grep -qE "Error: Unknown user:|futurerestore.*failed" "$log_file" 2>/dev/null; then
        warn "downr1n.sh stopped at its internal futurerestore call."
        info "Running lo1down's Termux-safe restore step automatically (no sudo)..."
        cmd_restore "$target_ver" "$ipsw_path"
    fi
}

# ── Interactive Beautiful Menu ────────────────────────────────────────────────
cmd_menu() {
    while true; do
        banner
        local pid_label="none"
        local pid
        pid="$(get_usb_pid)"
        if [ "$pid" = "1227" ]; then
            if is_pwnd; then pid_label="DFU · PWND"; else pid_label="DFU (05ac:1227)"; fi
        elif [ "$pid" = "1281" ]; then
            pid_label="Recovery (05ac:1281)"
        elif [ "$pid" = "12a8" ]; then
            pid_label="Normal iOS"
        fi
        printf "  ${C_DIM}Device:${C_RESET} ${C_WHITE}%s${C_RESET}    ${C_DIM}Dir:${C_RESET} %s\n\n" "$pid_label" "$(basename "$BASE_DIR")"
        printf "  ${C_CYAN}${C_BOLD}1${C_RESET})  Start Downgrade ${C_DIM}(full auto pipeline)${C_RESET}\n"
        printf "  ${C_CYAN}${C_BOLD}2${C_RESET})  Run Restore Only ${C_DIM}(skip prep, safe TMPDIR & flags)${C_RESET}\n"
        printf "  ${C_CYAN}${C_BOLD}3${C_RESET})  Build SSH Ramdisk ${C_DIM}(default: iOS %s)${C_RESET}\n" "$DEFAULT_RAMDISK_VER"
        printf "  ${C_CYAN}${C_BOLD}4${C_RESET})  Open SSH Tunnel ${C_DIM}(auto usbmuxd + LODAS banner)${C_RESET}\n"
        printf "  ${C_CYAN}${C_BOLD}5${C_RESET})  Status & work/ Files\n"
        printf "  ${C_CYAN}${C_BOLD}6${C_RESET})  Doctor ${C_DIM}(check root, USB, binaries, patches)${C_RESET}\n"
        printf "  ${C_CYAN}${C_BOLD}7${C_RESET})  DFU Mode Guide\n"
        printf "  ${C_CYAN}${C_BOLD}8${C_RESET})  Clean USB Processes ${C_DIM}(iproxy / usbmuxd / gaster)${C_RESET}\n"
        printf "  ${C_CYAN}${C_BOLD}9${C_RESET})  Reset Workspace ${C_DIM}(fresh start, keeps IPSW & blobs)${C_RESET}\n"
        printf "  ${C_CYAN}${C_BOLD}0${C_RESET})  Exit\n\n"
        printf "  ${C_BOLD}Choose [0-9]:${C_RESET} "
        local choice=""
        read -r choice || break
        case "$choice" in
            1)
                printf "\n  Target iOS version (e.g. 14.8, 13.7): "
                local ver=""
                read -r ver || true
                local ipsw=""
                ipsw="$(find "$BASE_DIR/ipsw" -maxdepth 1 -name '*.ipsw' 2>/dev/null | head -n 1 || true)"
                if [ -n "$ipsw" ]; then
                    printf "  Detected IPSW: ${C_CYAN}%s${C_RESET}\n" "${ipsw#$BASE_DIR/}"
                    printf "  Press Enter to use it or paste another path: "
                    local alt=""
                    read -r alt || true
                    [ -n "$alt" ] && ipsw="$alt"
                else
                    printf "  Path to .ipsw (or Enter to download later): "
                    read -r ipsw || true
                fi
                cmd_downgrade "$ver" "$ipsw"
                printf "\n  Press Enter to return to menu..."
                read -r _ || true
                ;;
            2)
                printf "\n  Target iOS version (optional, e.g. 14.8): "
                local rver=""
                read -r rver || true
                cmd_restore "$rver"
                printf "\n  Press Enter to return to menu..."
                read -r _ || true
                ;;
            3)
                printf "\n  Ramdisk iOS version [${DEFAULT_RAMDISK_VER}]: "
                local rdver=""
                read -r rdver || true
                cmd_ramdisk "${rdver:-$DEFAULT_RAMDISK_VER}"
                printf "\n  Press Enter to return to menu..."
                read -r _ || true
                ;;
            4)
                cmd_ssh
                ;;
            5)
                cmd_status
                printf "  Press Enter to return to menu..."
                read -r _ || true
                ;;
            6)
                cmd_doctor
                printf "  Press Enter to return to menu..."
                read -r _ || true
                ;;
            7)
                banner
                show_dfu_guide
                printf "\n  Press Enter to return to menu..."
                read -r _ || true
                ;;
            8)
                cmd_clean
                printf "  Press Enter to return to menu..."
                read -r _ || true
                ;;
            9)
                cmd_reset
                printf "  Press Enter to return to menu..."
                read -r _ || true
                ;;
            0|q|Q|exit)
                printf "\n  ${C_DIM}Bye! — Lodas/appleinternals${C_RESET}\n\n"
                exit 0
                ;;
            *)
                warn "Invalid option: $choice"
                sleep 1
                ;;
        esac
    done
}

# ── Reset Workspace Command (keeps ipsw/*.ipsw and blobs/) ────────────────────
cmd_reset() {
    require_root "reset"
    banner
    step "Reset Generated Workspace Files"
    hr
    info "This will clear: work/, boot/, logs/, ramdisk/boot/, temp cache & lockdirs."
    info "Your ipsw/*.ipsw and blobs/*.shsh2 will NOT be touched."
    printf "\n  Continue? [y/N]: "
    local ans=""
    read -r ans || true
    case "${ans:-N}" in
        y|Y|yes|YES)
            cleanup_all_usb
            rm -rf "$BASE_DIR/work/"* "$BASE_DIR/boot/"* "$BASE_DIR/logs/"* "$BASE_DIR/ramdisk/boot/"*                    /tmp/firmwares.json /tmp/lo1down_* "$TMPDIR/futurerestore/"* "$BASE_DIR/ipsw/"iPhone_*/ 2>/dev/null || true
            mkdir -p "$BASE_DIR/work" "$BASE_DIR/boot" "$BASE_DIR/logs" "$BASE_DIR/ramdisk/boot" "$TMPDIR/futurerestore" 2>/dev/null || true
            ok "Workspace reset complete — ready for a fresh run!"
            ;;
        *)
            info "Cancelled."
            ;;
    esac
    echo ""
}

# ── Clean Command ─────────────────────────────────────────────────────────────
cmd_clean() {
    require_root "clean"
    banner
    step "Cleaning stale USB & background processes"
    cleanup_all_usb
    info "Port 2222 and usbmuxd are now clean."
    echo ""
}

# ── Help ──────────────────────────────────────────────────────────────────────
cmd_help() {
    banner
    cat << EOF
  ${C_WHITE}${C_BOLD}Usage:${C_RESET}
    ${C_CYAN}./lo1down${C_RESET}                          Open interactive menu
    ${C_CYAN}./lo1down <command> [options]${C_RESET}      Run directly from CLI

  ${C_WHITE}${C_BOLD}Commands (with short aliases):${C_RESET}
    ${C_GREEN}menu${C_RESET}                               Interactive menu
    ${C_GREEN}dg${C_RESET} | downgrade <ver> [ipsw]        Full auto downgrade pipeline (--debug optional)
    ${C_GREEN}rs${C_RESET} | restore [ver] [ipsw]          Run safe futurerestore (--fresh-sep optional)
    ${C_GREEN}rd${C_RESET} | ramdisk [ios_ver]             Build SSH ramdisk (default: ${DEFAULT_RAMDISK_VER})
    ${C_GREEN}ssh${C_RESET}                                Auto-start tunnel, LODAS banner & SSH in
    ${C_GREEN}st${C_RESET} | status                        USB state, tunnel status & work/ files
    ${C_GREEN}doc${C_RESET} | doctor                       Run full diagnostics
    ${C_GREEN}dfu${C_RESET}                                DFU entry instructions
    ${C_GREEN}fix${C_RESET} | clean                        Stop iproxy, usbmuxd & gaster cleanly
    ${C_GREEN}reset${C_RESET}                              Clear generated files (keeps IPSW & blobs)
    ${C_GREEN}help${C_RESET}                               Show this help message

  ${C_WHITE}${C_BOLD}Quick Start (inside tsu):${C_RESET}
    ${C_CYAN}tsu && cd ${BASE_DIR} && ./lo1down${C_RESET}

  ${C_DIM}All logs are saved inside: logs/${C_RESET}

EOF
}

# ── Router ────────────────────────────────────────────────────────────────────
case "${1:-menu}" in
    menu|ui)
        cmd_menu
        ;;
    doctor|doc|diag|check)
        cmd_doctor
        ;;
    status|st)
        cmd_status
        ;;
    dfu)
        banner
        show_dfu_guide
        ;;
    ramdisk|rd)
        shift || true
        cmd_ramdisk "${1:-$DEFAULT_RAMDISK_VER}"
        ;;
    ssh)
        cmd_ssh
        ;;
    restore|rs)
        shift || true
        cmd_restore "${1:-}" "${2:-}" "${3:-}"
        ;;
    downgrade|dg|run)
        shift || true
        cmd_downgrade "${1:-}" "${2:-}" "${3:-}"
        ;;
    clean|fix)
        cmd_clean
        ;;
    reset)
        cmd_reset
        ;;
    help|--help|-h)
        cmd_help
        ;;
    *)
        banner
        err "Unknown command: $1"
        printf "\n  Run ${C_CYAN}./lo1down${C_RESET} for the menu or ${C_CYAN}./lo1down help${C_RESET} for commands.\n\n"
        exit 1
        ;;
esac