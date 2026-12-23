
#!/usr/bin/env sh
# ==========================================================
# COSMIC TEAM v3.0.13
# Moto E22 / E22i - borag / borago
#
# Integrated MTKClient + PROINFO patcher
# POSIX SH compatible
#
# CHANGELOG:
# v3.0.0  - Base single-shot 14-partition MTKClient backup.
# v3.0.8  - Removed awk -u; restored single-shot backup.
# v3.0.9  - Full EN/ES localization.
# v3.0.10 - Single-line in-place TUI.
# v3.0.11 - Alternate screen and persistent banner.
# v3.0.12 - Initial mawk compatibility fixes.
# v3.0.13 - Removed AWK from MTKClient live filter.
#           Fixed competing FIFO readers.
#           Added complete output logging.
#           Improved terminal colors and cleanup.
#           Improved POSIX shell compatibility.
# ==========================================================

set -u

VERSION="3.0.13"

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

case "$RAW_LANG" in
    es*|ES*) LANGUAGE=es ;;
    *) LANGUAGE=en ;;
esac

# ----------------------------------------------------------
# COLORS
# ----------------------------------------------------------

GREEN=''
RED=''
YELLOW=''
CYAN=''
BLUE=''
MAGENTA=''
WHITE=''
BOLD=''
DIM=''
RESET=''

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    GREEN=$(printf '\033[38;5;82m')
    RED=$(printf '\033[38;5;196m')
    YELLOW=$(printf '\033[38;5;220m')
    CYAN=$(printf '\033[38;5;51m')
    BLUE=$(printf '\033[38;5;39m')
    MAGENTA=$(printf '\033[38;5;213m')
    WHITE=$(printf '\033[38;5;255m')
    BOLD=$(printf '\033[1m')
    DIM=$(printf '\033[2m')
    RESET=$(printf '\033[0m')
fi

# ----------------------------------------------------------
# ARGUMENTS
# ----------------------------------------------------------

usage() {
    cat <<EOF
${BOLD}${CYAN}COSMIC TEAM v${VERSION}${RESET}

Usage:
  ./unlock-bootloader.sh [-verbose] [-lang=es|en]

Options:
  -v, --verbose     Show complete MTKClient output
  -lang=es          Spanish interface
  -lang=en          English interface
  -h, --help        Show this help
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -verbose|--verbose|-v)
            VERBOSE=1
            ;;
        -lang=es|--lang=es)
            LANGUAGE=es
            ;;
        -lang=en|--lang=en)
            LANGUAGE=en
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf '%sUnknown argument: %s%s\n' "$RED" "$1" "$RESET"
            exit 2
            ;;
    esac
    shift
done

# ----------------------------------------------------------
# TERMINAL / TUI
# ----------------------------------------------------------

ALT_ACTIVE=0
HEADER_ROWS=5
STATUS_LINE="INITIALIZING"

clip_text() {
    MAX="$1"
    TXT="$2"

    if [ "$MAX" -le 0 ]; then
        printf ''
        return
    fi

    LEN=$(printf '%s' "$TXT" | wc -m | tr -d ' ')

    if [ "$LEN" -gt "$MAX" ]; then
        if [ "$MAX" -gt 3 ]; then
            printf '%s...' "$(printf '%s' "$TXT" | cut -c "1-$((MAX - 3))")"
        else
            printf '%s' "$(printf '%s' "$TXT" | cut -c "1-$MAX")"
        fi
    else
        printf '%s' "$TXT"
    fi
}

draw_banner() {
    [ -t 1 ] || return 0

    COLS=$(tput cols 2>/dev/null || echo 80)

    case "$COLS" in
        ''|*[!0-9]*) COLS=80 ;;
    esac

    [ "$COLS" -lt 36 ] && COLS=36

    INNER=$((COLS - 4))

    ST_CLEAN=$(printf '%s' "$STATUS_LINE" | tr -d '\r\n')

    TOP_TITLE="COSMIC TEAM v${VERSION} // MOTO E22 / E22i"
    SUB_TITLE="COSMIC BORAGX | LANG: $(printf '%s' "$LANGUAGE" | tr '[:lower:]' '[:upper:]') | MODE: $([ "$VERBOSE" -eq 1 ] && echo VERBOSE || echo QUIET)"

    TOP_VIEW=$(clip_text "$INNER" "$TOP_TITLE")
    SUB_VIEW=$(clip_text "$INNER" "$SUB_TITLE")
    ST_VIEW=$(clip_text "$((INNER - 9))" "$ST_CLEAN")

    RULE=''
    I=0

    while [ "$I" -lt "$((COLS - 2))" ]; do
        RULE="${RULE}─"
        I=$((I + 1))
    done

    printf '\0337'

    printf '\033[1;1H\033[2K'
    printf '%s%s┌%s┐%s\n' "$CYAN" "$BOLD" "$RULE" "$RESET"

    printf '\033[2K'
    printf '%s│%s %s%-*s%s %s│%s\n' \
        "$CYAN" "$RESET" "$BOLD" "$INNER" "$TOP_VIEW" "$CYAN" "$RESET"

    printf '\033[2K'
    printf '%s│%s %-*s %s│%s\n' \
        "$CYAN" "$RESET" "$INNER" "$SUB_VIEW" "$CYAN" "$RESET"

    printf '\033[2K'
    printf '%s│%s %sSTATUS:%s %-*s %s│%s\n' \
        "$CYAN" "$RESET" "$YELLOW" "$RESET" \
        "$((INNER - 8))" "$ST_VIEW" "$CYAN" "$RESET"

    printf '\033[2K'
    printf '%s└%s┘%s' "$CYAN" "$RULE" "$RESET"

    printf '\0338'
}

enter_alt_screen() {
    [ -t 1 ] || return 0
    [ "$ALT_ACTIVE" -eq 1 ] && return 0

    ROWS=$(tput lines 2>/dev/null || echo 24)

    case "$ROWS" in
        ''|*[!0-9]*) ROWS=24 ;;
    esac

    [ "$ROWS" -lt 10 ] && ROWS=10

    printf '\033[?1049h\033[?25l'
    printf '\033[%d;%dr' "$((HEADER_ROWS + 1))" "$ROWS"
    printf '\033[%d;1H' "$((HEADER_ROWS + 1))"

    ALT_ACTIVE=1
    draw_banner
}

leave_alt_screen() {
    if [ "$ALT_ACTIVE" -eq 1 ]; then
        printf '\033[r\033[?25h\033[?1049l'
        ALT_ACTIVE=0
    fi
}

set_status() {
    STATUS_LINE=$(printf '%s' "$*" | tr -d '\r\n')
    draw_banner
}

line_status() {
    [ -t 1 ] || return 0

    printf '\033[%d;1H\033[2K%s' \
        "$((HEADER_ROWS + 1))" "$*"
}

ok() {
    set_status "OK: $*"
    line_status "${GREEN}[ OK ]${RESET} $*"
}

info() {
    set_status "RUN: $*"
    line_status "${CYAN}[ ** ]${RESET} $*"
}

warn() {
    set_status "WARN: $*"
    line_status "${YELLOW}[ !! ]${RESET} $*"
}

fail() {
    set_status "ERROR: $*"
    line_status "${RED}[ERROR]${RESET} $*"
}

# ----------------------------------------------------------
# CLEANUP
# ----------------------------------------------------------

RAW_FIFO_DIR=''

cleanup() {
    if [ -n "$RAW_FIFO_DIR" ] && [ -d "$RAW_FIFO_DIR" ]; then
        rm -rf "$RAW_FIFO_DIR"
    fi

    leave_alt_screen
}

trap 'cleanup' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# ----------------------------------------------------------
# LANGUAGE
# ----------------------------------------------------------

msg() {
    KEY="$1"

    if [ "$LANGUAGE" = es ]; then
        case "$KEY" in
            place_imgs) echo "Coloca las imágenes en:" ;;
            press_enter_imgs) echo "Presiona ENTER cuando estén listas..." ;;
            usb) echo "Conecta el teléfono APAGADO manteniendo botones para BROM..." ;;
            warn_patch) echo "Se escribirá proinfo_patched.bin en el teléfono." ;;
            ask_patch) echo "Escribe PATCH para continuar: " ;;
            warn_unlock) echo "Modificar SECCFG puede provocar un factory reset." ;;
            ask_unlock) echo "Escribe UNLOCK para continuar: " ;;
            fastboot_guide) echo "Desconecta USB y mantén Vol+ y Power hasta Fastboot." ;;
            fastboot_ready) echo "Presiona ENTER cuando estés listo..." ;;
            fastboot) echo "Esperando Fastboot..." ;;
            warn_lk) echo "Comprueba que CosmicLK corresponde a borag/borago." ;;
            ask_lk) echo "Escribe FLASH para continuar: " ;;
            warn_twrp) echo "Se reemplazará boot_a por TWRP." ;;
            ask_twrp) echo "Escribe TWRP para continuar: " ;;
            cancelled) echo "Cancelado." ;;
            op_cancelled) echo "Operación cancelada." ;;
            press_enter_exit) echo "Presiona ENTER para salir..." ;;
            done) echo "Proceso terminado correctamente." ;;
        esac
    else
        case "$KEY" in
            place_imgs) echo "Place the images inside:" ;;
            press_enter_imgs) echo "Press ENTER once the images are ready..." ;;
            usb) echo "Connect POWERED-OFF phone holding buttons for BROM..." ;;
            warn_patch) echo "proinfo_patched.bin will be written to the phone." ;;
            ask_patch) echo "Type PATCH to continue: " ;;
            warn_unlock) echo "Modifying SECCFG may trigger a factory reset." ;;
            ask_unlock) echo "Type UNLOCK to continue: " ;;
            fastboot_guide) echo "Unplug USB and hold Vol Up + Power for Fastboot." ;;
            fastboot_ready) echo "Press ENTER once ready..." ;;
            fastboot) echo "Waiting for Fastboot..." ;;
            warn_lk) echo "Verify CosmicLK matches borag/borago." ;;
            ask_lk) echo "Type FLASH to continue: " ;;
            warn_twrp) echo "boot_a will be replaced with TWRP." ;;
            ask_twrp) echo "Type TWRP to continue: " ;;
            cancelled) echo "Cancelled." ;;
            op_cancelled) echo "Operation cancelled." ;;
            press_enter_exit) echo "Press ENTER to exit..." ;;
            done) echo "Process completed successfully." ;;
        esac
    fi
}

# ----------------------------------------------------------
# TERMINAL LAUNCHER
# ----------------------------------------------------------

SELF=$(readlink -f "$0" 2>/dev/null || realpath "$0" 2>/dev/null || printf '%s' "$0")

launch_terminal() {
    [ "${COSMIC_IN_NEW_TERM:-0}" = 1 ] && return 1
    [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || return 1

    for TERM_BIN in x-terminal-emulator gnome-terminal xfce4-terminal mate-terminal konsole xterm; do
        if command -v "$TERM_BIN" >/dev/null 2>&1; then
            case "$TERM_BIN" in
                gnome-terminal)
                    gnome-terminal --title="Cosmic Team" -- \
                        env COSMIC_IN_NEW_TERM=1 sh "$SELF" "$@" \
                        >/dev/null 2>&1 &
                    ;;
                xfce4-terminal)
                    xfce4-terminal --hold --execute \
                        env COSMIC_IN_NEW_TERM=1 sh "$SELF" "$@" \
                        >/dev/null 2>&1 &
                    ;;
                konsole)
                    konsole --separate -e \
                        env COSMIC_IN_NEW_TERM=1 sh "$SELF" "$@" \
                        >/dev/null 2>&1 &
                    ;;
                *)
                    "$TERM_BIN" -e \
                        env COSMIC_IN_NEW_TERM=1 sh "$SELF" "$@" \
                        >/dev/null 2>&1 &
                    ;;
            esac

            return 0
        fi
    done

    return 1
}

if [ "${COSMIC_IN_NEW_TERM:-0}" != 1 ]; then
    if launch_terminal "$@"; then
        exit 0
    fi
fi

enter_alt_screen

# ----------------------------------------------------------
# DIRECTORIES
# ----------------------------------------------------------

mkdir -p "$COSMIC" "$BACKUP" "$MTK" || exit 1

: > "$LOG"
: > "$STEP_LOG"

# ----------------------------------------------------------
# ERROR HANDLING
# ----------------------------------------------------------

die() {
    fail "$*"
    warn "Log: $LOG"

    if [ -t 0 ]; then
        printf '\033[%d;1H\033[2K%s ' \
            "$((HEADER_ROWS + 1))" "$(msg press_enter_exit)"
        read -r _ || true
    fi

    exit 1
}

# ----------------------------------------------------------
# GENERIC COMMAND RUNNER
# ----------------------------------------------------------

run_step_once() {
    LABEL="$1"
    shift

    info "$LABEL"
    : > "$STEP_LOG"

    "$@" >"$STEP_LOG" 2>&1 &
    CMD_PID=$!

    I=0
    SP='|/-\'

    while kill -0 "$CMD_PID" 2>/dev/null; do
        IDX=$((I % 4 + 1))
        CH=$(printf '%s' "$SP" | cut -c "$IDX")

        line_status "${CYAN}[${CH}]${RESET} ${LABEL}"

        sleep 0.15
        I=$((I + 1))
    done

    wait "$CMD_PID"
    RC=$?

    cat "$STEP_LOG" >> "$LOG"

    return "$RC"
}

run_step() {
    LABEL="$1"
    shift

    run_step_once "$LABEL" "$@"
    RC=$?

    if [ "$RC" -ne 0 ]; then
        LAST_ERR=$(tail -n 1 "$STEP_LOG" 2>/dev/null | tr -d '\r\n')

        fail "$LABEL (exit $RC): $LAST_ERR"
        die "$(msg op_cancelled)"
    fi

    ok "$LABEL"
}

# ----------------------------------------------------------
# MTKCLIENT LIVE FILTER
#
# IMPORTANT:
# No AWK.
# No competing FIFO readers.
# One reader writes the COMPLETE log and updates the TUI.
# ----------------------------------------------------------

run_filtered_mtk() {
    RAW_FIFO_DIR=$(mktemp -d "${TMPDIR:-/tmp}/cosmic_mtk.XXXXXX") || return 1
    RAW_FIFO="$RAW_FIFO_DIR/output"

    mkfifo "$RAW_FIFO" || {
        rm -rf "$RAW_FIFO_DIR"
        RAW_FIFO_DIR=''
        return 1
    }

    # Single FIFO reader.
    # This avoids splitting output between tee and awk.

    (
        while IFS= read -r RAW_LINE || [ -n "$RAW_LINE" ]; do

            # Preserve the ORIGINAL output in the log.
            printf '%s\n' "$RAW_LINE" >> "$STEP_LOG"

            # Clean terminal carriage returns.
            CLEAN_LINE=$(printf '%s' "$RAW_LINE" | tr -d '\r')

            [ -z "$CLEAN_LINE" ] && continue

            STATUS=''

            case "$CLEAN_LINE" in

                *'Dumping partition "'*)
                    TMP="${CLEAN_LINE##*Dumping partition \"}"
                    TMP="${TMP%%\"*}"
                    STATUS="Dumping $TMP"
                    ;;

                *'All partitions were dumped'*)
                    STATUS="All partitions dumped"
                    ;;

                *'DA hash mismatch'*)
                    STATUS="DA hash mismatch - retry/continuing"
                    ;;

                *'Error on boot to send_data'*)
                    STATUS="Boot send_data warning"
                    ;;

                *'Waiting for PreLoader VCOM'*)
                    STATUS="Waiting PreLoader/BROM VCOM..."
                    ;;

                *'SOC_ID:'*)
                    STATUS="Handshake SOC_ID detected"
                    ;;

                *'Disconnect'*|*'disconnect'*)
                    STATUS="USB disconnect detected"
                    ;;

                *'Error'*|*'ERROR'*|*'error'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'Failed'*|*'FAILED'*|*'failed'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'Timeout'*|*'timeout'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'partition'*|*'Partition'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'USB'*|*'usb'*|*'USB'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'BROM'*|*'Preloader'*|*'preloader'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'Handshake'*|*'handshake'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'Writing'*|*'Reading'*|*'Dumping'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'Wrote'*|*'Read'*|*'Dumped'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'Progress'*|*'progress'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'Finished'*|*'Done'*|*'done'*)
                    STATUS="$CLEAN_LINE"
                    ;;

                *'as '*)
                    case "$CLEAN_LINE" in
                        */*)
                            STATUS="Dumped ${CLEAN_LINE##*/}"
                            ;;
                    esac
                    ;;

                *)
                    continue
                    ;;
            esac

            # Remove terminal control characters.
            STATUS=$(printf '%s' "$STATUS" | tr -d '\001-\010\013-\037')

            STATUS=$(clip_text 100 "$STATUS")

            if [ -n "$STATUS" ]; then
                line_status "${CYAN}[MTK]${RESET} ${WHITE}${STATUS}${RESET}"
            fi

        done < "$RAW_FIFO"
    ) &

    READER_PID=$!

    # MTKClient writes into the FIFO.
    "$@" >"$RAW_FIFO" 2>&1
    CMD_RC=$?

    # Wait until all output has been consumed and logged.
    wait "$READER_PID" 2>/dev/null || true

    rm -rf "$RAW_FIFO_DIR"
    RAW_FIFO_DIR=''

    return "$CMD_RC"
}

# ----------------------------------------------------------
# MTKCLIENT RETRY ENGINE
# ----------------------------------------------------------

run_mtk_step() {
    LABEL="$1"
    shift

    ATTEMPT=1

    info "$(msg usb)"

    while true; do
        : > "$STEP_LOG"

        if [ "$VERBOSE" -eq 1 ]; then
            "$@" >>"$STEP_LOG" 2>&1
            RC=$?
        else
            run_filtered_mtk "$@"
            RC=$?
        fi

        cat "$STEP_LOG" >> "$LOG"

        if [ "$RC" -eq 0 ]; then
            ok "$LABEL"
            return 0
        fi

        warn "MTKClient exit ($RC) attempt #$ATTEMPT. Re-listening..."

        ATTEMPT=$((ATTEMPT + 1))

        sleep 0.2
    done
}

# ----------------------------------------------------------
# FASTBOOT JOKES
# ----------------------------------------------------------

random_fastboot_joke() {
    N_MOD=$(($(date +%s) % 5))

    if [ "$LANGUAGE" = es ]; then
        case "$N_MOD" in
            0) echo "¿Ya te dio bootloop o todavía ni empieza?" ;;
            1) echo "¡Felicidades, brickeaste tu Motoputa E22!" ;;
            2) echo "¿Sí apretaste Vol+ y Power?" ;;
            3) echo "Fastboot jugando a las escondidas..." ;;
            *) echo "Si huele a quemado no era el script..." ;;
        esac
    else
        case "$N_MOD" in
            0) echo "You are in a bootloop now!" ;;
            1) echo "Great! You bricked your Motoputa E22!" ;;
            2) echo "Hold Vol Up + Power!" ;;
            3) echo "Fastboot is taking a coffee break..." ;;
            *) echo "Still waiting for Fastboot..." ;;
        esac
    fi
}

# ----------------------------------------------------------
# FASTBOOT DETECTION
# ----------------------------------------------------------

wait_fastboot_forever() {
    LABEL="$1"
    N=0

    while true; do
        FB=$(fastboot devices 2>/dev/null | sed -n '1s/[[:space:]].*//p')

        if [ -n "$FB" ]; then
            printf '%s' "$FB"
            return 0
        fi

        if [ $((N % 8)) -eq 0 ]; then
            JOKE=$(random_fastboot_joke)
            line_status "${YELLOW}[${N}s]${RESET} ${JOKE}"
        else
            line_status "${CYAN}${LABEL}: ${N}s${RESET}"
        fi

        sleep 1
        N=$((N + 1))
    done
}

# ----------------------------------------------------------
# CONFIRMATIONS
# ----------------------------------------------------------

prompt_confirm() {
    WARN_TXT="$1"
    ASK_TXT="$2"
    EXPECTED="$3"

    warn "$WARN_TXT"

    printf '\033[%d;1H\033[2K%s' \
        "$((HEADER_ROWS + 1))" "$ASK_TXT"

    IFS= read -r CONFIRM || CONFIRM=''

    [ "$CONFIRM" = "$EXPECTED" ] || die "$(msg cancelled)"
}

# ----------------------------------------------------------
# IMAGE DETECTION
# ----------------------------------------------------------

set_status "IMAGE DETECTION"

find_twrp() {
    find "$COSMIC" -maxdepth 1 -type f -iname '*twrp*.img' -print
}

find_lk() {
    find "$COSMIC" -maxdepth 1 -type f -iname '*cosmiclk*.img' -print
}

select_image() {
    NAME="$1"
    RESULT="$2"

    COUNT=$(printf '%s\n' "$RESULT" | grep -c '[^[:space:]]' || true)

    [ "$COUNT" -gt 0 ] || die "No $NAME image found in $COSMIC"

    [ "$COUNT" -eq 1 ] || die "Multiple $NAME images found. Keep only one."

    printf '%s\n' "$RESULT"
}

TWRP_FOUND=$(find_twrp)
LK_FOUND=$(find_lk)

if [ -z "$TWRP_FOUND" ] || [ -z "$LK_FOUND" ]; then
    warn "$(msg place_imgs) $COSMIC"

    printf '\033[%d;1H\033[2K%s ' \
        "$((HEADER_ROWS + 1))" "$(msg press_enter_imgs)"

    read -r _ || true

    TWRP_FOUND=$(find_twrp)
    LK_FOUND=$(find_lk)
fi

TWRP_IMG=$(select_image TWRP "$TWRP_FOUND")
LK_IMG=$(select_image CosmicLK "$LK_FOUND")

[ -s "$TWRP_IMG" ] || die "TWRP image is empty."
[ -s "$LK_IMG" ] || die "CosmicLK image is empty."

ok "TWRP: $(basename "$TWRP_IMG") | LK: $(basename "$LK_IMG")"

# ----------------------------------------------------------
# APT DEPENDENCIES
# ----------------------------------------------------------

export DEBIAN_FRONTEND=noninteractive

run_step "APT update" sudo apt-get update -qq

run_step "APT dependencies" sudo apt-get install -y -qq \
    git \
    python3 \
    python3-usb \
    python3-serial \
    python3-pycryptodome \
    python3-colorama \
    python3-requests \
    python3-pyelftools \
    curl \
    android-tools-fastboot \
    libusb-1.0-0 \
    libusb-1.0-0-dev \
    udev \
    usbutils \
    coreutils

# ----------------------------------------------------------
# MTKCLIENT
# ----------------------------------------------------------

export GIT_TERMINAL_PROMPT=0

if [ -d "$MTK/.git" ]; then
    run_step "Updating MTKClient" \
        git -C "$MTK" pull --ff-only -q
else
    rm -rf "$MTK"

    run_step "Cloning MTKClient" \
        git clone --depth=1 -q "$REPO" "$MTK"
fi

[ -s "$MTK/mtk.py" ] || die "mtk.py not found."

# ----------------------------------------------------------
# DOWNLOAD DA
# ----------------------------------------------------------

if [ ! -s "$MTK/DA_BORAG.bin" ]; then
    run_step "Downloading DA_BORAG.bin" \
        curl -fLsS \
        --retry 2 \
        --connect-timeout 15 \
        --max-time 240 \
        "$DA_URL" \
        -o "$MTK/DA_BORAG.bin"
fi

[ -s "$MTK/DA_BORAG.bin" ] || die "DA_BORAG.bin missing."

ok "DA_BORAG.bin ready."

# ----------------------------------------------------------
# UDEV RULES
# ----------------------------------------------------------

sudo tee /etc/udev/rules.d/51-cosmic-mtk.rules >/dev/null <<'EOF'
SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="22b8", MODE="0666", GROUP="plugdev"
EOF

run_step "Setting USB permissions" \
    sudo chmod 644 /etc/udev/rules.d/51-cosmic-mtk.rules

sudo udevadm control --reload-rules >/dev/null 2>&1 || true
sudo udevadm trigger --subsystem-match=usb >/dev/null 2>&1 || true

sudo -v || true

ok "USB rules installed."

# ----------------------------------------------------------
# BACKUP - 14 PARTITIONS
# ----------------------------------------------------------

PARTITIONS="boot_a,boot_b,vbmeta_a,vbmeta_b,vbmeta_system_a,vbmeta_system_b,vbmeta_vendor_a,vbmeta_vendor_b,nvdata,nvcfg,seccfg,proinfo,nvram,logo"

FILES="$BACKUP/boot_a.bin,$BACKUP/boot_b.bin,$BACKUP/vbmeta_a.bin,$BACKUP/vbmeta_b.bin,$BACKUP/vbmeta_system_a.bin,$BACKUP/vbmeta_system_b.bin,$BACKUP/vbmeta_vendor_a.bin,$BACKUP/vbmeta_vendor_b.bin,$BACKUP/nvdata.bin,$BACKUP/nvcfg.bin,$BACKUP/seccfg.bin,$BACKUP/proinfo.bin,$BACKUP/nvram.bin,$BACKUP/logo.bin"

run_mtk_step "Backing up 14 partitions" \
    sudo env PYTHONUNBUFFERED=1 \
    python3 "$MTK/mtk.py" \
    r "$PARTITIONS" "$FILES" \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# VERIFY BACKUPS
# ----------------------------------------------------------

for NAME in \
    boot_a boot_b \
    vbmeta_a vbmeta_b \
    vbmeta_system_a vbmeta_system_b \
    vbmeta_vendor_a vbmeta_vendor_b \
    nvdata nvcfg seccfg proinfo nvram logo
do
    [ -s "$BACKUP/$NAME.bin" ] || die "Backup missing: $NAME.bin"
done

ok "14 backups verified."

# ----------------------------------------------------------
# PROINFO PATCH
# ----------------------------------------------------------

python3 - "$BACKUP/proinfo.bin" "$MTK/proinfo_patched.bin" "$LANGUAGE" <<'PY'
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
        raise SystemExit(
            f"Unexpected byte at 0xCD9: {original.hex()}"
        )

with target.open("rb") as f:
    f.seek(0xCD9)
    verified = f.read(1)

if verified != b"\x62":
    raise SystemExit("PROINFO verification failed")

print("PROINFO patch verified successfully.")
PY

RC=$?

[ "$RC" -eq 0 ] || die "PROINFO patch failed."

ok "Patched PROINFO verified."

# ----------------------------------------------------------
# WRITE PROINFO
# ----------------------------------------------------------

prompt_confirm \
    "$(msg warn_patch)" \
    "$(msg ask_patch)" \
    "PATCH"

run_mtk_step "Writing PROINFO" \
    sudo env PYTHONUNBUFFERED=1 \
    python3 "$MTK/mtk.py" \
    w proinfo "$MTK/proinfo_patched.bin" \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# UNLOCK SECCFG
# ----------------------------------------------------------

prompt_confirm \
    "$(msg warn_unlock)" \
    "$(msg ask_unlock)" \
    "UNLOCK"

run_mtk_step "Unlocking SECCFG" \
    sudo env PYTHONUNBUFFERED=1 \
    python3 "$MTK/mtk.py" \
    da seccfg unlock \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# FASTBOOT
# ----------------------------------------------------------

warn "$(msg fastboot_guide)"

if [ -t 0 ]; then
    printf '\033[%d;1H\033[2K%s' \
        "$((HEADER_ROWS + 1))" "$(msg fastboot_ready)"

    read -r _ || true
fi

FB=$(wait_fastboot_forever "$(msg fastboot)")

ok "Fastboot detected: $FB"

# ----------------------------------------------------------
# FLASH COSMICLK
# ----------------------------------------------------------

prompt_confirm \
    "$(msg warn_lk)" \
    "$(msg ask_lk)" \
    "FLASH"

run_step "Flashing CosmicLK" \
    fastboot flash lk_a "$LK_IMG"

# ----------------------------------------------------------
# REBOOT BOOTLOADER
# ----------------------------------------------------------

run_step "Rebooting bootloader" \
    fastboot reboot bootloader

FB=$(wait_fastboot_forever "$(msg fastboot)")

ok "Bootloader detected: $FB"

# ----------------------------------------------------------
# FLASH TWRP
# ----------------------------------------------------------

prompt_confirm \
    "$(msg warn_twrp)" \
    "$(msg ask_twrp)" \
    "TWRP"

run_step "Flashing TWRP" \
    fastboot flash boot_a "$TWRP_IMG"

# ----------------------------------------------------------
# FINISH
# ----------------------------------------------------------

ok "$(msg done)"

set_status "COSMIC TEAM COMPLETED"

line_status "${GREEN}${BOLD}[SUCCESS]${RESET} $(msg done)"

printf '\n'

printf '%sBackup:%s %s\n' "$CYAN" "$RESET" "$BACKUP"
printf '%sLog:%s %s\n' "$CYAN" "$RESET" "$LOG"

if [ -t 0 ]; then
    printf '\033[%d;1H\033[2K%s ' \
        "$((HEADER_ROWS + 1))" "$(msg press_enter_exit)"

    read -r _ || true
fi

exit 0
