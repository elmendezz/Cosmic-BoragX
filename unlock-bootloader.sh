#!/bin/bash
# ==========================================================
# COSMIC TEAM v3.0.18
# Moto E22 / E22i - borag / borago
# MTKCLIENT + PROINFO PATCHER + FASTBOOT + TWRP
# Bash required. Do not invoke with sh.
#
# v3.0.18
# - Fixes immediate terminal closure: never relaunches when an
#   interactive terminal is already attached.
# - All child execution uses Bash, never sh.
# - GUI launch uses a persistent terminal and preserves exit code.
# - Safer signal/cleanup handling and clearer diagnostics.
# - Retains automatic image discovery, MTK progress display,
#   backup verification, PROINFO patch, and Fastboot workflow.
# ==========================================================

set -u

VERSION="3.0.18"
REPO="https://github.com/bkerler/mtkclient.git"
DA_URL="https://github.com/elmendezz/Cosmic-BoragX/releases/download/da-v1/DA_BORAG.bin"
COSMIC="${COSMIC_WORK_DIR:-$HOME/Cosmic}"
BACKUP="$COSMIC/backup"
MTK="$COSMIC/mtkclient"
LOG="$COSMIC/unlock-bootloader.log"
STEP_LOG="$COSMIC/step.log"
VERBOSE=0
LANGUAGE="en"

RAW_LANG="${LC_ALL:-${LC_MESSAGES:-${LANG:-en_US}}}"
case "$RAW_LANG" in es*|ES*) LANGUAGE=es ;; *) LANGUAGE=en ;; esac

# ---------------------------- Arguments -------------------
usage() {
    cat <<USAGE
COSMIC TEAM v${VERSION}
Usage: bash $0 [-verbose|-v] [-lang=es|en]
Options:
  -v, --verbose   Show complete MTKClient output
  -lang=es        Spanish
  -lang=en        English
  -h, --help      Show this help
USAGE
}
while (($#)); do
    case "$1" in
        -verbose|--verbose|-v) VERBOSE=1 ;;
        -lang=es|--lang=es) LANGUAGE=es ;;
        -lang=en|--lang=en) LANGUAGE=en ;;
        -h|--help) usage; exit 0 ;;
        *) printf 'Unknown argument: %s\n' "$1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

# ---------------------------- Colors -----------------------
GREEN='' RED='' YELLOW='' CYAN='' BLUE='' MAGENTA='' WHITE='' DIM='' BOLD='' RESET=''
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    GREEN=$'\033[38;5;82m'; RED=$'\033[38;5;196m'; YELLOW=$'\033[38;5;220m'
    CYAN=$'\033[38;5;51m'; BLUE=$'\033[38;5;39m'; MAGENTA=$'\033[38;5;213m'
    WHITE=$'\033[38;5;255m'; DIM=$'\033[2m'; BOLD=$'\033[1m'; RESET=$'\033[0m'
fi

ALT_ACTIVE=0
EXIT_SUMMARY=''
EXIT_IS_ERROR=0
CMD_PID=''
READER_PID=''
RAW_FIFO_DIR=''
OPERATION_ROW=6
PROGRESS_ROW=7
SCROLL_START=8
STATUS_LINE="INITIALIZING"
OPERATION_LINE="Waiting..."
PROGRESS_LINE="Waiting for MTKClient..."
TERM_COLS=80
TERM_ROWS=24
FASTBOOT_SERIAL=''

get_terminal_size() {
    TERM_COLS=$(tput cols 2>/dev/null || echo 80)
    TERM_ROWS=$(tput lines 2>/dev/null || echo 24)
    [[ "$TERM_COLS" =~ ^[0-9]+$ ]] || TERM_COLS=80
    [[ "$TERM_ROWS" =~ ^[0-9]+$ ]] || TERM_ROWS=24
    (( TERM_COLS < 36 )) && TERM_COLS=36
    (( TERM_ROWS < 10 )) && TERM_ROWS=10
}

clip_text() {
    local max="$1" txt="$2"
    (( max > 0 )) || return 0
    if ((${#txt} > max)); then
        if ((max > 3)); then printf '%s...' "${txt:0:max-3}"; else printf '%s' "${txt:0:max}"; fi
    else printf '%s' "$txt"; fi
}
clean_text() { printf '%s' "$*" | tr -d '\r\n'; }

# ---------------------------- UI ---------------------------
draw_banner() {
    [[ -t 1 ]] || return 0
    get_terminal_size
    local inner=$((TERM_COLS - 4)) title sub st rule
    title="COSMIC TEAM v${VERSION} // MOTO E22 / E22i"
    sub="COSMIC BORAGX | LANG: ${LANGUAGE^^} | MODE: $([[ $VERBOSE -eq 1 ]] && echo VERBOSE || echo QUIET)"
    title=$(clip_text "$inner" "$title")
    sub=$(clip_text "$inner" "$sub")
    st=$(clip_text "$((inner - 9))" "$STATUS_LINE")
    printf -v rule '%*s' "$((TERM_COLS - 2))" ''
    rule=${rule// /─}
    printf '\0337\033[1;1H\033[2K%s%s┌%s┐%s\n' "$CYAN" "$BOLD" "$rule" "$RESET"
    printf '\033[2K%s│%s %s%-*s%s %s│%s\n' "$CYAN" "$RESET" "$BOLD" "$inner" "$title" "$CYAN" "$RESET"
    printf '\033[2K%s│%s %-*s %s│%s\n' "$CYAN" "$RESET" "$inner" "$sub" "$CYAN" "$RESET"
    printf '\033[2K%s│%s %sSTATUS:%s %-*s %s│%s\n' "$CYAN" "$RESET" "$YELLOW" "$RESET" "$((inner - 8))" "$st" "$CYAN" "$RESET"
    printf '\033[2K%s└%s┘%s' "$CYAN" "$rule" "$RESET"
    printf '\0338'
}
draw_live_lines() {
    [[ -t 1 ]] || return 0
    printf '\0337\033[%d;1H\033[2K%s[OPERATION]%s %s' "$OPERATION_ROW" "$CYAN" "$RESET" "$OPERATION_LINE"
    printf '\033[%d;1H\033[2K%s[PROGRESS]%s %s\0338' "$PROGRESS_ROW" "$GREEN" "$RESET" "$PROGRESS_LINE"
}
enter_alt_screen() {
    [[ -t 1 && $ALT_ACTIVE -eq 0 ]] || return 0
    get_terminal_size
    printf '\033[?1049h\033[2J\033[3J\033[H\033[?25l\033[%d;%dr\033[%d;1H' "$SCROLL_START" "$TERM_ROWS" "$SCROLL_START"
    ALT_ACTIVE=1
    draw_banner
    draw_live_lines
}
leave_alt_screen() {
    if ((ALT_ACTIVE)); then
        printf '\033[r\033[?25h\033[?1049l\033[2J\033[H'
        ALT_ACTIVE=0
    fi
}
set_status() { STATUS_LINE=$(clean_text "$@"); draw_banner; }
set_operation() {
    OPERATION_LINE=$(clean_text "$@")
    [[ -t 1 ]] || return 0
    printf '\0337\033[%d;1H\033[2K%s[OPERATION]%s %s\0338' "$OPERATION_ROW" "$CYAN" "$RESET" "$OPERATION_LINE"
}
set_progress() {
    PROGRESS_LINE=$(clean_text "$@")
    [[ -t 1 ]] || return 0
    printf '\0337\033[%d;1H\033[2K%s[PROGRESS]%s %s\0338' "$PROGRESS_ROW" "$GREEN" "$RESET" "$PROGRESS_LINE"
}
append_log_line() {
    [[ -t 1 ]] || return 0
    get_terminal_size
    printf '\033[%d;1H\033[2K%b\n' "$TERM_ROWS" "$*"
}
line_status() { append_log_line "$*"; }
ok() { set_status "OK: $*"; line_status "${GREEN}[ OK ]${RESET} $*"; }
info() { set_status "RUN: $*"; line_status "${CYAN}[ ** ]${RESET} $*"; }
warn() { set_status "WARN: $*"; line_status "${YELLOW}[ !! ]${RESET} $*"; }
fail() { set_status "ERROR: $*"; line_status "${RED}[ERROR]${RESET} $*"; }

# ---------------------------- Language ---------------------
msg() {
    local key="$1"
    if [[ $LANGUAGE == es ]]; then
        case "$key" in
            place_imgs) echo "Coloca las imágenes en:";; waiting_imgs) echo "Buscando imágenes automáticamente...";;
            usb) echo "Conecta el teléfono APAGADO manteniendo botones para BROM...";;
            warn_patch) echo "Se escribirá proinfo_patched.bin en el teléfono.";; ask_patch) echo "Escribe PATCH para continuar (Ctrl+C para salir): ";;
            warn_unlock) echo "Modificar SECCFG puede provocar un factory reset y borrar datos.";; ask_unlock) echo "Escribe UNLOCK para continuar (Ctrl+C para salir): ";;
            fastboot_guide) echo "Entra en Fastboot con Vol+ y Power. La detección es automática.";; fastboot) echo "Esperando dispositivo Fastboot...";;
            warn_lk) echo "Se flasheará CosmicLK en la partición lk_a.";; ask_lk) echo "Escribe FLASH para continuar (Ctrl+C para salir): ";;
            warn_twrp) echo "Se reemplazará boot_a por TWRP.";; ask_twrp) echo "Escribe TWRP para continuar (Ctrl+C para salir): ";;
            mismatch_confirm) echo "Entrada incorrecta. Inténtalo de nuevo o presiona Ctrl+C para salir.";;
            cancelled) echo "Cancelado.";; op_cancelled) echo "Operación cancelada.";; press_enter_exit) echo "Presiona ENTER para salir...";; done) echo "Proceso terminado correctamente.";;
        esac
    else
        case "$key" in
            place_imgs) echo "Place the images inside:";; waiting_imgs) echo "Automatically searching for images...";;
            usb) echo "Connect POWERED-OFF phone holding buttons for BROM...";;
            warn_patch) echo "proinfo_patched.bin will be written to the phone.";; ask_patch) echo "Type PATCH to continue (Ctrl+C to exit): ";;
            warn_unlock) echo "Modifying SECCFG may trigger a factory reset and erase data.";; ask_unlock) echo "Type UNLOCK to continue (Ctrl+C to exit): ";;
            fastboot_guide) echo "Enter Fastboot using Vol Up + Power. Detection is automatic.";; fastboot) echo "Waiting for Fastboot device...";;
            warn_lk) echo "CosmicLK will be flashed to lk_a.";; ask_lk) echo "Type FLASH to continue (Ctrl+C to exit): ";;
            warn_twrp) echo "boot_a will be replaced with TWRP.";; ask_twrp) echo "Type TWRP to continue (Ctrl+C to exit): ";;
            mismatch_confirm) echo "Invalid input. Try again or press Ctrl+C to exit.";;
            cancelled) echo "Cancelled.";; op_cancelled) echo "Operation cancelled.";; press_enter_exit) echo "Press ENTER to exit...";; done) echo "Process completed successfully.";;
        esac
    fi
}

# ---------------------------- Cleanup ----------------------
cleanup() {
    local rc=$?
    [[ -n "$CMD_PID" ]] && kill "$CMD_PID" 2>/dev/null || true
    [[ -n "$READER_PID" ]] && kill "$READER_PID" 2>/dev/null || true
    [[ -n "$RAW_FIFO_DIR" && -d "$RAW_FIFO_DIR" ]] && rm -rf "$RAW_FIFO_DIR"
    leave_alt_screen
    if ((EXIT_IS_ERROR)) || ((rc != 0)); then
        printf '\n%s[ERROR]%s %s\n' "$RED" "$RESET" "${EXIT_SUMMARY:-Script exited with code $rc}"
        if [[ -s "$LOG" ]]; then
            printf '%s--- Last lines of %s ---%s\n' "$YELLOW" "$LOG" "$RESET"
            tail -n 25 "$LOG" 2>/dev/null || true
        fi
    fi
}
trap cleanup EXIT
trap 'EXIT_IS_ERROR=1; EXIT_SUMMARY="Interrupted (SIGINT)"; exit 130' INT
trap 'EXIT_IS_ERROR=1; EXIT_SUMMARY="Terminated (SIGTERM)"; exit 143' TERM

# ---------------------------- Terminal launcher ------------
# Use the absolute script path and its direct /bin/bash shebang.
# Do not assume that the word "bash" is the script filename.
SELF=$(readlink -f -- "$0" 2>/dev/null || realpath -- "$0" 2>/dev/null || printf '%s' "$0")
launch_terminal() {
    [[ ${COSMIC_IN_NEW_TERM:-0} == 1 ]] && return 1
    [[ -n ${DISPLAY:-}${WAYLAND_DISPLAY:-} ]] || return 1
    local bin
    for bin in gnome-terminal xfce4-terminal mate-terminal konsole xterm x-terminal-emulator; do
        command -v "$bin" >/dev/null 2>&1 || continue
        case "$bin" in
            gnome-terminal)
                gnome-terminal --title="Cosmic Team" -- bash -c '
                    script=$1; shift
                    COSMIC_IN_NEW_TERM=1 "$script" "$@"
                    rc=$?
                    echo
                    echo "COSMIC TEAM exit code: $rc"
                    read -r -p "Press ENTER to close..."
                    exit "$rc"
                ' cosmic-launcher "$SELF" "$@" >/dev/null 2>&1 & ;;
            xfce4-terminal)
                xfce4-terminal --hold --execute bash -c '
                    script=$1; shift
                    COSMIC_IN_NEW_TERM=1 "$script" "$@"
                    rc=$?
                    echo
                    echo "COSMIC TEAM exit code: $rc"
                    read -r -p "Press ENTER to close..."
                    exit "$rc"
                ' cosmic-launcher "$SELF" "$@" >/dev/null 2>&1 & ;;
            *)
                "$bin" -e bash -c '
                    script=$1; shift
                    COSMIC_IN_NEW_TERM=1 "$script" "$@"
                    rc=$?
                    echo
                    echo "COSMIC TEAM exit code: $rc"
                    read -r -p "Press ENTER to close..."
                    exit "$rc"
                ' cosmic-launcher "$SELF" "$@" >/dev/null 2>&1 & ;;
        esac
        return 0
    done
    return 1
}
if [[ ${COSMIC_IN_NEW_TERM:-0} != 1 ]] && { [[ ! -t 0 ]] || [[ ! -t 1 ]]; }; then
    if launch_terminal "$@"; then exit 0; fi
    echo "ERROR: No interactive terminal is available." >&2
    echo "Run: /bin/bash \"$SELF\" $*" >&2
    exit 1
fi

# ---------------------------- Initialization ---------------
enter_alt_screen
mkdir -p "$COSMIC" "$BACKUP" "$MTK" || { echo "Cannot create $COSMIC" >&2; exit 1; }
: > "$LOG"
: > "$STEP_LOG"

die() {
    EXIT_IS_ERROR=1
    EXIT_SUMMARY="$*"
    fail "$*"
    warn "Log: $LOG"
    if [[ -t 0 ]]; then
        get_terminal_size
        printf '\033[%d;1H\033[2K%s ' "$TERM_ROWS" "$(msg press_enter_exit)"
        read -r _ || true
    fi
    exit 1
}

# ---------------------------- Generic runner ----------------
run_step_once() {
    local label="$1" rc i=0 spinner='|/-\\' idx ch
    shift
    info "$label"
    : > "$STEP_LOG"
    "$@" >"$STEP_LOG" 2>&1 &
    CMD_PID=$!
    while kill -0 "$CMD_PID" 2>/dev/null; do
        idx=$((i % 4 + 1)); ch=$(printf '%s' "$spinner" | cut -c "$idx")
        set_progress "${CYAN}[${ch}]${RESET} $label"
        sleep 0.15
        i=$((i + 1))
    done
    wait "$CMD_PID"; rc=$?; CMD_PID=''
    cat "$STEP_LOG" >> "$LOG"
    return "$rc"
}
run_step() {
    local label="$1" rc last_err
    shift
    run_step_once "$label" "$@"; rc=$?
    if ((rc != 0)); then
        last_err=$(tail -n 1 "$STEP_LOG" 2>/dev/null | tr -d '\r\n')
        die "$label (exit $rc): $last_err"
    fi
    set_progress "Done."
    ok "$label"
}

# ---------------------------- MTKClient stream --------------
run_filtered_mtk() {
    local rc
    RAW_FIFO_DIR=$(mktemp -d "${TMPDIR:-/tmp}/cosmic_mtk.XXXXXX") || return 1
    local raw_fifo="$RAW_FIFO_DIR/output"
    mkfifo "$raw_fifo" || { rm -rf "$RAW_FIFO_DIR"; RAW_FIFO_DIR=''; return 1; }
    : > "$STEP_LOG"
    (
        local last_progress='' raw clean tmp
        while IFS= read -r raw || [[ -n $raw ]]; do
            printf '%s\n' "$raw" >> "$STEP_LOG"
            [[ -n $raw ]] || continue
            clean=$(printf '%s' "$raw" | sed -E $'s/\x1B\\[[0-9;?]*[ -/]*[@-~]//g')
            [[ -n $clean ]] || continue
            case "$clean" in
                Progress:*|*' Progress:'*|*'Done |'*|*'Read: ('*|*'Write: ('*|*'% Read:'*|*'% Write:'*)
                    if [[ $clean != "$last_progress" ]]; then set_progress "$clean"; last_progress=$clean; fi ;;
                *'Dumping partition "'*) tmp=${clean##*Dumping partition \"}; tmp=${tmp%%\"*}; set_operation "Dumping $tmp" ;;
                *'All partitions were dumped'*) set_operation "All partitions dumped" ;;
                *'DA hash mismatch'*) set_operation "DA hash mismatch - retry/continuing" ;;
                *'Error on boot to send_data'*) set_operation "Boot send_data warning" ;;
                *'Waiting for PreLoader VCOM'*) set_operation "Waiting PreLoader/BROM VCOM..." ;;
                *'SOC_ID:'*) set_operation "Handshake SOC_ID detected" ;;
                *'Disconnect'*|*'disconnect'*) set_operation "USB disconnect detected" ;;
                *'ERROR'*|*'Error'*|*'error'*|*'FAILED'*|*'Failed'*|*'failed'*|*'Timeout'*|*'timeout'*) set_operation "$clean" ;;
                *'Dumping'*|*'Reading'*|*'Writing'*|*'Wrote'*|*'BROM'*|*'Preloader'*|*'preloader'*|*'Handshake'*|*'USB'*|*'usb'*|*'partition'*|*'Partition'*|*'Finished'*|*'done'*) set_operation "$clean" ;;
                *'as '*) case "$clean" in */*) set_operation "Dumped ${clean##*/}";; esac ;;
            esac
        done < <(tr '\r' '\n' < "$raw_fifo")
    ) &
    READER_PID=$!
    "$@" > "$raw_fifo" 2>&1; rc=$?
    wait "$READER_PID" 2>/dev/null || true
    READER_PID=''
    rm -rf "$RAW_FIFO_DIR"; RAW_FIFO_DIR=''
    return "$rc"
}
run_mtk_step() {
    local label="$1" attempt=1 rc
    shift
    info "$(msg usb)"
    set_operation "$label"
    set_progress "Waiting for MTKClient..."
    while true; do
        : > "$STEP_LOG"
        if ((VERBOSE)); then
            "$@" 2>&1 | tee "$STEP_LOG"
            rc=${PIPESTATUS[0]}
            cat "$STEP_LOG" >> "$LOG"
        else
            run_filtered_mtk "$@"; rc=$?
            cat "$STEP_LOG" >> "$LOG"
        fi
        if ((rc == 0)); then set_progress "Operation completed."; ok "$label"; return 0; fi
        warn "MTKClient exit ($rc) attempt #$attempt. Re-listening..."
        set_operation "Waiting for BROM reconnect..."
        set_progress "Attempt: $attempt"
        attempt=$((attempt + 1))
        sleep 0.5
    done
}

# ---------------------------- Fastboot ----------------------
wait_fastboot_forever() {
    local label="$1" elapsed=0 output serial
    FASTBOOT_SERIAL=''
    set_operation "$label"
    set_progress "Searching for Fastboot device..."
    while true; do
        output=$(fastboot devices 2>/dev/null || true)
        serial=$(printf '%s\n' "$output" | awk 'NF {print $1; exit}')
        if [[ -n $serial ]]; then
            FASTBOOT_SERIAL=$serial
            set_operation "FASTBOOT CONNECTED: $FASTBOOT_SERIAL"
            set_progress "Device detected - continuing automatically."
            return 0
        fi
        set_operation "$label"
        set_progress "Elapsed: ${elapsed}s | Waiting for device..."
        sleep 1; elapsed=$((elapsed + 1))
    done
}
require_fastboot() {
    FASTBOOT_SERIAL=''
    wait_fastboot_forever "$(msg fastboot)"
    [[ -n $FASTBOOT_SERIAL ]] || die "Fastboot serial unavailable."
    ok "Fastboot device detected: $FASTBOOT_SERIAL"
}

# ---------------------------- Confirmations -----------------
prompt_confirm() {
    local warning="$1" question="$2" expected="$3" answer
    warn "$warning"
    while true; do
        get_terminal_size
        printf '\033[%d;1H\033[2K%s' "$TERM_ROWS" "$question"
        printf '\033[?25h'
        IFS= read -r answer || answer=''
        printf '\033[?25l'
        [[ $answer == "$expected" ]] && return 0
        warn "$(msg mismatch_confirm)"
    done
}

# ---------------------------- Image detection ---------------
find_twrp() { find "$COSMIC" -maxdepth 1 -type f -iname '*twrp*.img' -print; }
find_lk() { find "$COSMIC" -maxdepth 1 -type f -iname '*cosmiclk*.img' -print; }
select_image() {
    local name="$1" results="$2" count
    count=$(printf '%s\n' "$results" | grep -c '[^[:space:]]' || true)
    ((count > 0)) || die "No $name image found in $COSMIC"
    ((count == 1)) || die "Multiple $name images found. Keep only one."
    printf '%s\n' "$results"
}
set_status "IMAGE DETECTION"
while true; do
    TWRP_FOUND=$(find_twrp)
    LK_FOUND=$(find_lk)
    [[ -n $TWRP_FOUND && -n $LK_FOUND ]] && break
    set_status "WAITING FOR IMAGES"
    set_operation "$(msg waiting_imgs)"
    set_progress "$COSMIC"
    sleep 2
done
TWRP_IMG=$(select_image TWRP "$TWRP_FOUND")
LK_IMG=$(select_image CosmicLK "$LK_FOUND")
[[ -s $TWRP_IMG ]] || die "TWRP image is empty."
[[ -s $LK_IMG ]] || die "CosmicLK image is empty."
ok "TWRP image found: $(basename "$TWRP_IMG")"
ok "CosmicLK image found: $(basename "$LK_IMG")"

# ---------------------------- Backup configuration ---------
mkdir -p "$BACKUP" || die "Cannot create backup directory."
BACKUP=$(cd "$BACKUP" && pwd -P) || die "Cannot resolve backup directory."
PARTITIONS="boot_a,boot_b,vbmeta_a,vbmeta_b,vbmeta_system_a,vbmeta_system_b,vbmeta_vendor_a,vbmeta_vendor_b,nvdata,nvcfg,seccfg,proinfo,nvram,logo"
FILES="$BACKUP/boot_a.bin,$BACKUP/boot_b.bin,$BACKUP/vbmeta_a.bin,$BACKUP/vbmeta_b.bin,$BACKUP/vbmeta_system_a.bin,$BACKUP/vbmeta_system_b.bin,$BACKUP/vbmeta_vendor_a.bin,$BACKUP/vbmeta_vendor_b.bin,$BACKUP/nvdata.bin,$BACKUP/nvcfg.bin,$BACKUP/seccfg.bin,$BACKUP/proinfo.bin,$BACKUP/nvram.bin,$BACKUP/logo.bin"

# ---------------------------- APT ---------------------------
export DEBIAN_FRONTEND=noninteractive
run_step "APT update" sudo apt-get update -qq
run_step "APT dependencies" sudo apt-get install -y -qq \
    git python3 python3-usb python3-serial python3-pycryptodome \
    python3-colorama python3-requests python3-pyelftools curl \
    android-tools-fastboot libusb-1.0-0 libusb-1.0-0-dev udev usbutils coreutils

# ---------------------------- MTKClient --------------------
export GIT_TERMINAL_PROMPT=0
if [[ -d $MTK/.git ]]; then
    run_step "Updating MTKClient" git -C "$MTK" pull --ff-only -q
else
    rm -rf "$MTK"
    run_step "Cloning MTKClient" git clone --depth=1 -q "$REPO" "$MTK"
fi
[[ -s $MTK/mtk.py ]] || die "mtk.py not found."

# ---------------------------- Download DA ------------------
if [[ ! -s $MTK/DA_BORAG.bin ]]; then
    run_step "Downloading DA_BORAG.bin" curl -fLsS --retry 2 --connect-timeout 15 --max-time 240 "$DA_URL" -o "$MTK/DA_BORAG.bin"
fi
[[ -s $MTK/DA_BORAG.bin ]] || die "DA_BORAG.bin missing."
ok "DA_BORAG.bin ready."

# ---------------------------- UDEV --------------------------
sudo tee /etc/udev/rules.d/51-cosmic-mtk.rules >/dev/null <<'UDEV'
SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="22b8", MODE="0666", GROUP="plugdev"
UDEV
run_step "Setting USB permissions" sudo chmod 644 /etc/udev/rules.d/51-cosmic-mtk.rules
sudo udevadm control --reload-rules >/dev/null 2>&1 || true
sudo udevadm trigger --subsystem-match=usb >/dev/null 2>&1 || true
sudo -v || true
ok "USB rules installed."

# ---------------------------- Backup 14 partitions ----------
set_operation "Preparing 14 partition backup"
set_progress "Waiting for BROM..."
run_mtk_step "Backing up 14 partitions" sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" r "$PARTITIONS" "$FILES" --loader="$MTK/DA_BORAG.bin"

# ---------------------------- Verify backups ----------------
BACKUP_COUNT=0
for NAME in boot_a boot_b vbmeta_a vbmeta_b vbmeta_system_a vbmeta_system_b vbmeta_vendor_a vbmeta_vendor_b nvdata nvcfg seccfg proinfo nvram logo; do
    FILE="$BACKUP/$NAME.bin"
    [[ -s $FILE ]] || die "Backup missing or empty: $FILE"
    BACKUP_COUNT=$((BACKUP_COUNT + 1))
    SIZE=$(wc -c < "$FILE" | tr -d ' ')
    line_status "${GREEN}[BACKUP ${BACKUP_COUNT}/14]${RESET} ${NAME}.bin (${SIZE} bytes)"
done
((BACKUP_COUNT == 14)) || die "Backup count mismatch."
ok "14 backups verified."

# ---------------------------- PROINFO patch -----------------
python3 - "$BACKUP/proinfo.bin" "$MTK/proinfo_patched.bin" <<'PY'
from pathlib import Path
import shutil
import sys
source = Path(sys.argv[1])
target = Path(sys.argv[2])
if not source.is_file():
    raise SystemExit("PROINFO source does not exist")
if source.stat().st_size <= 0xCD9:
    raise SystemExit("Invalid PROINFO size")
shutil.copy2(source, target)
with target.open("r+b") as f:
    f.seek(0xCD9)
    original = f.read(1)
    if original == b"\x61":
        f.seek(0xCD9)
        f.write(b"\x62")
        f.flush()
    elif original == b"\x62":
        print("PROINFO already patched.")
    else:
        raise SystemExit(f"Unexpected byte at 0xCD9: {original.hex()}")
with target.open("rb") as f:
    f.seek(0xCD9)
    verified = f.read(1)
if verified != b"\x62":
    raise SystemExit("PROINFO verification failed")
print("PROINFO patch verified successfully.")
PY
RC=$?
((RC == 0)) || die "PROINFO patch failed."
ok "PROINFO patched and verified."

# ---------------------------- Write PROINFO -----------------
prompt_confirm "$(msg warn_patch)" "$(msg ask_patch)" "PATCH"
run_mtk_step "Writing PROINFO" sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" w proinfo "$MTK/proinfo_patched.bin" --loader="$MTK/DA_BORAG.bin"

# ---------------------------- Unlock SECCFG -----------------
prompt_confirm "$(msg warn_unlock)" "$(msg ask_unlock)" "UNLOCK"
run_mtk_step "Unlocking SECCFG" sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" da seccfg unlock --loader="$MTK/DA_BORAG.bin"

# ---------------------------- Fastboot ----------------------
warn "$(msg fastboot_guide)"
require_fastboot

# ---------------------------- Flash CosmicLK ----------------
prompt_confirm "$(msg warn_lk)" "$(msg ask_lk)" "FLASH"
run_step "Flashing CosmicLK" fastboot -s "$FASTBOOT_SERIAL" flash lk_a "$LK_IMG"

# ---------------------------- Reboot bootloader -------------
run_step "Rebooting bootloader" fastboot -s "$FASTBOOT_SERIAL" reboot bootloader
FASTBOOT_SERIAL=''
require_fastboot

# ---------------------------- Flash TWRP --------------------
prompt_confirm "$(msg warn_twrp)" "$(msg ask_twrp)" "TWRP"
run_step "Flashing TWRP" fastboot -s "$FASTBOOT_SERIAL" flash boot_a "$TWRP_IMG"

# ---------------------------- Finish ------------------------
set_status "COSMIC TEAM COMPLETED"
set_operation "All operations completed."
set_progress "SUCCESS"
ok "$(msg done)"
printf '\n%sBackup directory:%s %s\n' "$CYAN" "$RESET" "$BACKUP"
printf '%sLog:%s %s\n' "$CYAN" "$RESET" "$LOG"
if [[ -t 0 ]]; then
    get_terminal_size
    printf '\033[%d;1H\033[2K%s ' "$TERM_ROWS" "$(msg press_enter_exit)"
    read -r _ || true
fi
exit 0
