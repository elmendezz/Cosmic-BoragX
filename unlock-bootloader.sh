#!/usr/bin/env sh
# ==========================================================
# COSMIC TEAM v3.0.17
# Moto E22 / E22i - borag / borago
#
# MTKCLIENT + PROINFO PATCHER + FASTBOOT + TWRP
# POSIX SH COMPATIBLE
#
# CHANGELOG
# v3.0.15 - Automatic Fastboot detection; no ENTER required.
#           Fastboot messages remain visible while waiting.
#           Explicit serial selection for Fastboot operations.
#           Removed image model/name validation.
#           Automatic image discovery without ENTER.
#           MTK progress duplicate suppression.
#           Improved progress display and CR/LF handling.
#           Preserved destructive-operation confirmations.
# v3.0.16 - Clear alt-screen on entry and scroll log lines cleanly
#           so stale MTKClient output never lingers/overlaps.
#           Retry confirmation prompts on invalid input until
#           exact match or Ctrl+C.
#           Print error summary and tail of unlock-bootloader.log
#           on exit; halt immediately before Fastboot on error.
# v3.0.17 - Route MTKClient Done/Read/Write bar lines strictly
#           to [PROGRESS] instead of [OPERATION].
#           Flush scrollback on alt-screen entry/exit so no
#           stale lines remain pinned above the UI.
# ==========================================================

set -u

VERSION="3.0.17"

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
DIM=''
BOLD=''
RESET=''

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    GREEN=$(printf '\033[38;5;82m')
    RED=$(printf '\033[38;5;196m')
    YELLOW=$(printf '\033[38;5;220m')
    CYAN=$(printf '\033[38;5;51m')
    BLUE=$(printf '\033[38;5;39m')
    MAGENTA=$(printf '\033[38;5;213m')
    WHITE=$(printf '\033[38;5;255m')
    DIM=$(printf '\033[2m')
    BOLD=$(printf '\033[1m')
    RESET=$(printf '\033[0m')
fi

# ----------------------------------------------------------
# ARGUMENTS
# ----------------------------------------------------------

usage() {
    cat <<EOF
COSMIC TEAM v${VERSION}

Usage:
  ./unlock-bootloader.sh [-verbose] [-lang=es|en]

Options:
  -v, --verbose     Complete MTKClient output
  -lang=es          Spanish
  -lang=en          English
  -h, --help        Help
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
# GLOBAL TERMINAL STATE
# ----------------------------------------------------------

ALT_ACTIVE=0
EXIT_SUMMARY=''
EXIT_IS_ERROR=0

OPERATION_ROW=6
PROGRESS_ROW=7
SCROLL_START=8

STATUS_LINE="INITIALIZING"
OPERATION_LINE="Waiting..."
PROGRESS_LINE="Waiting for MTKClient..."

TERM_COLS=80
TERM_ROWS=24

get_terminal_size() {
    TERM_COLS=$(tput cols 2>/dev/null || printf '80')
    TERM_ROWS=$(tput lines 2>/dev/null || printf '24')

    case "$TERM_COLS" in
        ''|*[!0-9]*) TERM_COLS=80 ;;
    esac

    case "$TERM_ROWS" in
        ''|*[!0-9]*) TERM_ROWS=24 ;;
    esac

    [ "$TERM_COLS" -lt 36 ] && TERM_COLS=36
    [ "$TERM_ROWS" -lt 10 ] && TERM_ROWS=10
}

# ----------------------------------------------------------
# TEXT HELPERS
# ----------------------------------------------------------

clip_text() {
    MAX="$1"
    TXT="$2"

    [ "$MAX" -gt 0 ] || return 0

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

clean_text() {
    printf '%s' "$1" | tr -d '\r\n'
}

# ----------------------------------------------------------
# BANNER
# ----------------------------------------------------------

draw_banner() {
    [ -t 1 ] || return 0

    get_terminal_size

    INNER=$((TERM_COLS - 4))

    TOP_TITLE="COSMIC TEAM v${VERSION} // MOTO E22 / E22i"
    SUB_TITLE="COSMIC BORAGX | LANG: $(printf '%s' "$LANGUAGE" | tr '[:lower:]' '[:upper:]') | MODE: $([ "$VERBOSE" -eq 1 ] && echo VERBOSE || echo QUIET)"

    TOP_VIEW=$(clip_text "$INNER" "$TOP_TITLE")
    SUB_VIEW=$(clip_text "$INNER" "$SUB_TITLE")
    ST_VIEW=$(clip_text "$((INNER - 9))" "$STATUS_LINE")

    RULE=''
    I=0

    while [ "$I" -lt "$((TERM_COLS - 2))" ]; do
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

# ----------------------------------------------------------
# LIVE LINES
# ----------------------------------------------------------

draw_live_lines() {
    [ -t 1 ] || return 0

    printf '\0337'
    printf '\033[%d;1H\033[2K' "$OPERATION_ROW"
    printf '%s[OPERATION]%s %s' "$CYAN" "$RESET" "$OPERATION_LINE"

    printf '\033[%d;1H\033[2K' "$PROGRESS_ROW"
    printf '%s[PROGRESS]%s %s' "$GREEN" "$RESET" "$PROGRESS_LINE"
    printf '\0338'
}

enter_alt_screen() {
    [ -t 1 ] || return 0
    [ "$ALT_ACTIVE" -eq 1 ] && return 0

    get_terminal_size

    printf '\033[?1049h\033[2J\033[3J\033[H\033[?25l'
    printf '\033[%d;%dr' "$SCROLL_START" "$TERM_ROWS"
    printf '\033[%d;1H' "$SCROLL_START"

    ALT_ACTIVE=1

    draw_banner
    draw_live_lines
}

leave_alt_screen() {
    if [ "$ALT_ACTIVE" -eq 1 ]; then
        printf '\033[r\033[?25h\033[?1049l\033[2J\033[H'
        ALT_ACTIVE=0
    fi
}

set_status() {
    STATUS_LINE=$(clean_text "$*")
    draw_banner
}

set_operation() {
    OPERATION_LINE=$(clean_text "$*")

    [ -t 1 ] || return 0

    printf '\0337'
    printf '\033[%d;1H\033[2K' "$OPERATION_ROW"
    printf '%s[OPERATION]%s %s' "$CYAN" "$RESET" "$OPERATION_LINE"
    printf '\0338'
}

set_progress() {
    PROGRESS_LINE=$(clean_text "$*")

    [ -t 1 ] || return 0

    printf '\0337'
    printf '\033[%d;1H\033[2K' "$PROGRESS_ROW"
    printf '%s[PROGRESS]%s %s' "$GREEN" "$RESET" "$PROGRESS_LINE"
    printf '\0338'
}

append_log_line() {
    [ -t 1 ] || return 0
    get_terminal_size
    printf '\033[%d;1H\033[2K%s\n' "$TERM_ROWS" "$*"
}

line_status() {
    append_log_line "$*"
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
# LANGUAGE
# ----------------------------------------------------------

msg() {
    KEY="$1"

    if [ "$LANGUAGE" = es ]; then
        case "$KEY" in
            place_imgs) echo "Coloca las imágenes en:" ;;
            waiting_imgs) echo "Buscando imágenes automáticamente..." ;;
            usb) echo "Conecta el teléfono APAGADO manteniendo botones para BROM..." ;;
            warn_patch) echo "Se escribirá proinfo_patched.bin en el teléfono." ;;
            ask_patch) echo "Escribe PATCH para continuar (Ctrl+C para salir): " ;;
            warn_unlock) echo "Modificar SECCFG puede provocar un factory reset y borrar datos." ;;
            ask_unlock) echo "Escribe UNLOCK para continuar (Ctrl+C para salir): " ;;
            fastboot_guide) echo "Entra en Fastboot con Vol+ y Power. La detección es automática." ;;
            fastboot) echo "Esperando dispositivo Fastboot..." ;;
            warn_lk) echo "Se flasheará CosmicLK en la partición lk_a." ;;
            ask_lk) echo "Escribe FLASH para continuar (Ctrl+C para salir): " ;;
            warn_twrp) echo "Se reemplazará boot_a por TWRP." ;;
            ask_twrp) echo "Escribe TWRP para continuar (Ctrl+C para salir): " ;;
            mismatch_confirm) echo "Entrada incorrecta. Inténtalo de nuevo o presiona Ctrl+C para salir." ;;
            cancelled) echo "Cancelado." ;;
            op_cancelled) echo "Operación cancelada." ;;
            press_enter_exit) echo "Presiona ENTER para salir..." ;;
            done) echo "Proceso terminado correctamente." ;;
        esac
    else
        case "$KEY" in
            place_imgs) echo "Place the images inside:" ;;
            waiting_imgs) echo "Automatically searching for images..." ;;
            usb) echo "Connect POWERED-OFF phone holding buttons for BROM..." ;;
            warn_patch) echo "proinfo_patched.bin will be written to the phone." ;;
            ask_patch) echo "Type PATCH to continue (Ctrl+C to exit): " ;;
            warn_unlock) echo "Modifying SECCFG may trigger a factory reset and erase data." ;;
            ask_unlock) echo "Type UNLOCK to continue (Ctrl+C to exit): " ;;
            fastboot_guide) echo "Enter Fastboot using Vol Up + Power. Detection is automatic." ;;
            fastboot) echo "Waiting for Fastboot device..." ;;
            warn_lk) echo "CosmicLK will be flashed to lk_a." ;;
            ask_lk) echo "Type FLASH to continue (Ctrl+C to exit): " ;;
            warn_twrp) echo "boot_a will be replaced with TWRP." ;;
            ask_twrp) echo "Type TWRP to continue (Ctrl+C to exit): " ;;
            mismatch_confirm) echo "Invalid input. Try again or press Ctrl+C to exit." ;;
            cancelled) echo "Cancelled." ;;
            op_cancelled) echo "Operation cancelled." ;;
            press_enter_exit) echo "Press ENTER to exit..." ;;
            done) echo "Process completed successfully." ;;
        esac
    fi
}

# ----------------------------------------------------------
# CLEANUP
# ----------------------------------------------------------

RAW_FIFO_DIR=''
READER_PID=''
CMD_PID=''

cleanup() {
    if [ -n "$CMD_PID" ]; then
        kill "$CMD_PID" 2>/dev/null || true
    fi

    if [ -n "$READER_PID" ]; then
        kill "$READER_PID" 2>/dev/null || true
    fi

    if [ -n "$RAW_FIFO_DIR" ] && [ -d "$RAW_FIFO_DIR" ]; then
        rm -rf "$RAW_FIFO_DIR"
    fi

    leave_alt_screen

    if [ "$EXIT_IS_ERROR" -eq 1 ] && [ -n "$EXIT_SUMMARY" ]; then
        printf '\n%s[ERROR]%s %s\n' "$RED" "$RESET" "$EXIT_SUMMARY"
        if [ -s "$LOG" ]; then
            printf '%s--- Last lines of %s ---%s\n' "$YELLOW" "$LOG" "$RESET"
            tail -n 20 "$LOG" 2>/dev/null || true
        fi
    fi
}

trap 'cleanup' EXIT
trap 'EXIT_IS_ERROR=1; EXIT_SUMMARY="Interrupted (SIGINT)"; exit 130' INT
trap 'EXIT_IS_ERROR=1; EXIT_SUMMARY="Terminated (SIGTERM)"; exit 143' TERM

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

# ----------------------------------------------------------
# INITIALIZATION
# ----------------------------------------------------------

enter_alt_screen

mkdir -p "$COSMIC" "$BACKUP" "$MTK" || exit 1

: > "$LOG"
: > "$STEP_LOG"

die() {
    EXIT_IS_ERROR=1
    EXIT_SUMMARY="$*"
    fail "$*"
    warn "Log: $LOG"

    if [ -t 0 ]; then
        printf '\033[%d;1H\033[2K%s ' \
            "$TERM_ROWS" "$(msg press_enter_exit)"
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

        set_progress "${CYAN}[${CH}]${RESET} $LABEL"

        sleep 0.15
        I=$((I + 1))
    done

    wait "$CMD_PID"
    RC=$?
    CMD_PID=''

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
        die "$LABEL (exit $RC): $LAST_ERR"
    fi

    set_progress "Done."
    ok "$LABEL"
}

# ----------------------------------------------------------
# MTKCLIENT STREAM READER
# ----------------------------------------------------------

run_filtered_mtk() {
    RAW_FIFO_DIR=$(mktemp -d "${TMPDIR:-/tmp}/cosmic_mtk.XXXXXX") || return 1

    RAW_FIFO="$RAW_FIFO_DIR/output"

    mkfifo "$RAW_FIFO" || {
        rm -rf "$RAW_FIFO_DIR"
        RAW_FIFO_DIR=''
        return 1
    }

    : > "$STEP_LOG"

    (
        LAST_PROGRESS=''

        tr '\r' '\n' < "$RAW_FIFO" |
        while IFS= read -r RAW_LINE || [ -n "${RAW_LINE:-}" ]; do

            printf '%s\n' "$RAW_LINE" >> "$STEP_LOG"

            # Ignore empty lines generated by CR/LF combinations.
            [ -n "$RAW_LINE" ] || continue

            # Remove terminal escape sequences from display text.
            CLEAN_LINE=$(printf '%s' "$RAW_LINE" |
                sed -E 's/\x1B\[[0-9;?]*[ -\/]*[@-~]//g')

            [ -n "$CLEAN_LINE" ] || continue

            case "$CLEAN_LINE" in
                Progress:*|*' Progress:'*|*'Done |'*|*'Read: ('*|*'Write: ('*|*'% Read:'*|*'% Write:'*)
                    # Route progress/bar lines strictly to [PROGRESS] and suppress duplicates.
                    if [ "$CLEAN_LINE" != "$LAST_PROGRESS" ]; then
                        set_progress "$CLEAN_LINE"
                        LAST_PROGRESS="$CLEAN_LINE"
                    fi
                    continue
                    ;;

                *'Dumping partition "'*)
                    TMP="${CLEAN_LINE##*Dumping partition \"}"
                    TMP="${TMP%%\"*}"
                    set_operation "Dumping $TMP"
                    continue
                    ;;

                *'All partitions were dumped'*)
                    set_operation "All partitions dumped"
                    continue
                    ;;

                *'DA hash mismatch'*)
                    set_operation "DA hash mismatch - retry/continuing"
                    continue
                    ;;

                *'Error on boot to send_data'*)
                    set_operation "Boot send_data warning"
                    continue
                    ;;

                *'Waiting for PreLoader VCOM'*)
                    set_operation "Waiting PreLoader/BROM VCOM..."
                    continue
                    ;;

                *'SOC_ID:'*)
                    set_operation "Handshake SOC_ID detected"
                    continue
                    ;;

                *'Disconnect'*|*'disconnect'*)
                    set_operation "USB disconnect detected"
                    continue
                    ;;

                *'ERROR'*|*'Error'*|*'error'*)
                    set_operation "$CLEAN_LINE"
                    continue
                    ;;

                *'FAILED'*|*'Failed'*|*'failed'*)
                    set_operation "$CLEAN_LINE"
                    continue
                    ;;

                *'Timeout'*|*'timeout'*)
                    set_operation "$CLEAN_LINE"
                    continue
                    ;;

                *'Dumping'*|*'Reading'*|*'Writing'*|*'Wrote'*)
                    set_operation "$CLEAN_LINE"
                    continue
                    ;;

                *'BROM'*|*'Preloader'*|*'preloader'*|*'Handshake'*)
                    set_operation "$CLEAN_LINE"
                    continue
                    ;;

                *'USB'*|*'usb'*|*'partition'*|*'Partition'*)
                    set_operation "$CLEAN_LINE"
                    continue
                    ;;

                *'Finished'*|*'done'*)
                    set_operation "$CLEAN_LINE"
                    continue
                    ;;

                *'as '*)
                    case "$CLEAN_LINE" in
                        */*)
                            set_operation "Dumped ${CLEAN_LINE##*/}"
                            ;;
                    esac
                    continue
                    ;;

                *)
                    continue
                    ;;
            esac
        done
    ) &

    READER_PID=$!

    "$@" > "$RAW_FIFO" 2>&1
    CMD_RC=$?

    wait "$READER_PID" 2>/dev/null || true
    READER_PID=''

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
    set_operation "$LABEL"
    set_progress "Waiting for MTKClient..."

    while true; do
        : > "$STEP_LOG"

        if [ "$VERBOSE" -eq 1 ]; then
            "$@" >> "$STEP_LOG" 2>&1
            RC=$?
            cat "$STEP_LOG" >> "$LOG"
        else
            run_filtered_mtk "$@"
            RC=$?
            cat "$STEP_LOG" >> "$LOG"
        fi

        if [ "$RC" -eq 0 ]; then
            set_progress "Operation completed."
            ok "$LABEL"
            return 0
        fi

        warn "MTKClient exit ($RC) attempt #$ATTEMPT. Re-listening..."

        set_operation "Waiting for BROM reconnect..."
        set_progress "Attempt: $ATTEMPT"

        ATTEMPT=$((ATTEMPT + 1))
        sleep 0.5
    done
}

# ----------------------------------------------------------
# FASTBOOT DETECTION
# ----------------------------------------------------------

FASTBOOT_SERIAL=''

wait_fastboot_forever() {
    LABEL="$1"
    ELAPSED=0
    FASTBOOT_SERIAL=''

    set_operation "$LABEL"
    set_progress "Searching for Fastboot device..."

    while true; do
        FB_OUTPUT=$(fastboot devices 2>/dev/null || true)

        FB_SERIAL=$(printf '%s\n' "$FB_OUTPUT" |
            sed -n '1{s/[[:space:]].*$//; /^$/d; p;}')

        if [ -n "$FB_SERIAL" ]; then
            FASTBOOT_SERIAL="$FB_SERIAL"

            set_operation "FASTBOOT CONNECTED: $FASTBOOT_SERIAL"
            set_progress "Device detected - continuing automatically."

            return 0
        fi

        # Persistent operation message; only elapsed time changes.
        set_operation "$LABEL"
        set_progress "Elapsed: ${ELAPSED}s | Waiting for device..."

        sleep 1
        ELAPSED=$((ELAPSED + 1))
    done
}

require_fastboot() {
    FASTBOOT_SERIAL=''

    wait_fastboot_forever "$(msg fastboot)"

    [ -n "$FASTBOOT_SERIAL" ] || die "Fastboot serial unavailable."

    ok "Fastboot device detected: $FASTBOOT_SERIAL"
}

# ----------------------------------------------------------
# CONFIRMATIONS
# ----------------------------------------------------------

prompt_confirm() {
    WARN_TXT="$1"
    ASK_TXT="$2"
    EXPECTED="$3"

    warn "$WARN_TXT"

    while true; do
        printf '\033[%d;1H\033[2K%s' "$TERM_ROWS" "$ASK_TXT"
        printf '\033[?25h'
        IFS= read -r CONFIRM || CONFIRM=''
        printf '\033[?25l'

        if [ "$CONFIRM" = "$EXPECTED" ]; then
            return 0
        fi

        warn "$(msg mismatch_confirm)"
    done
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
    IMAGE_NAME="$1"
    IMAGE_RESULTS="$2"

    IMAGE_COUNT=$(printf '%s\n' "$IMAGE_RESULTS" |
        grep -c '[^[:space:]]' || true)

    [ "$IMAGE_COUNT" -gt 0 ] ||
        die "No $IMAGE_NAME image found in $COSMIC"

    [ "$IMAGE_COUNT" -eq 1 ] ||
        die "Multiple $IMAGE_NAME images found. Keep only one."

    printf '%s\n' "$IMAGE_RESULTS"
}

# Wait automatically for images. No ENTER required.
while true; do
    TWRP_FOUND=$(find_twrp)
    LK_FOUND=$(find_lk)

    if [ -n "$TWRP_FOUND" ] && [ -n "$LK_FOUND" ]; then
        break
    fi

    set_status "WAITING FOR IMAGES"
    set_operation "$(msg waiting_imgs)"
    set_progress "$COSMIC"

    sleep 2
done

TWRP_IMG=$(select_image TWRP "$TWRP_FOUND")
LK_IMG=$(select_image CosmicLK "$LK_FOUND")

[ -s "$TWRP_IMG" ] || die "TWRP image is empty."
[ -s "$LK_IMG" ] || die "CosmicLK image is empty."

# No borag/borago filename or model validation.
ok "TWRP image found: $(basename "$TWRP_IMG")"
ok "CosmicLK image found: $(basename "$LK_IMG")"

# ----------------------------------------------------------
# BACKUP DIRECTORY
# ----------------------------------------------------------

mkdir -p "$BACKUP" || die "Cannot create backup directory."

BACKUP=$(cd "$BACKUP" && pwd -P) ||
    die "Cannot resolve backup directory."

PARTITIONS="boot_a,boot_b,vbmeta_a,vbmeta_b,vbmeta_system_a,vbmeta_system_b,vbmeta_vendor_a,vbmeta_vendor_b,nvdata,nvcfg,seccfg,proinfo,nvram,logo"

FILES="$BACKUP/boot_a.bin,$BACKUP/boot_b.bin,$BACKUP/vbmeta_a.bin,$BACKUP/vbmeta_b.bin,$BACKUP/vbmeta_system_a.bin,$BACKUP/vbmeta_system_b.bin,$BACKUP/vbmeta_vendor_a.bin,$BACKUP/vbmeta_vendor_b.bin,$BACKUP/nvdata.bin,$BACKUP/nvcfg.bin,$BACKUP/seccfg.bin,$BACKUP/proinfo.bin,$BACKUP/nvram.bin,$BACKUP/logo.bin"

# ----------------------------------------------------------
# APT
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
# DA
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
# UDEV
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
# BACKUP 14 PARTITIONS
# ----------------------------------------------------------

set_operation "Preparing 14 partition backup"
set_progress "Waiting for BROM..."

run_mtk_step "Backing up 14 partitions" \
    sudo env PYTHONUNBUFFERED=1 \
    python3 "$MTK/mtk.py" \
    r "$PARTITIONS" "$FILES" \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# VERIFY BACKUPS
# ----------------------------------------------------------

BACKUP_COUNT=0

for NAME in \
    boot_a boot_b \
    vbmeta_a vbmeta_b \
    vbmeta_system_a vbmeta_system_b \
    vbmeta_vendor_a vbmeta_vendor_b \
    nvdata nvcfg seccfg proinfo nvram logo
do
    FILE="$BACKUP/$NAME.bin"

    if [ ! -s "$FILE" ]; then
        die "Backup missing or empty: $FILE"
    fi

    BACKUP_COUNT=$((BACKUP_COUNT + 1))
    SIZE=$(wc -c < "$FILE" | tr -d ' ')

    line_status "${GREEN}[BACKUP ${BACKUP_COUNT}/14]${RESET} ${NAME}.bin (${SIZE} bytes)"
done

[ "$BACKUP_COUNT" -eq 14 ] || die "Backup count mismatch."

ok "14 backups verified."

# ----------------------------------------------------------
# PROINFO PATCH
# ----------------------------------------------------------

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

ok "PROINFO patched and verified."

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
# ENTER FASTBOOT AUTOMATICALLY
# ----------------------------------------------------------

warn "$(msg fastboot_guide)"

# No ENTER prompt here. The script waits until Fastboot appears.
require_fastboot

# ----------------------------------------------------------
# FLASH COSMICLK
# ----------------------------------------------------------

prompt_confirm \
    "$(msg warn_lk)" \
    "$(msg ask_lk)" \
    "FLASH"

run_step "Flashing CosmicLK" \
    fastboot -s "$FASTBOOT_SERIAL" flash lk_a "$LK_IMG"

# ----------------------------------------------------------
# REBOOT BOOTLOADER
# ----------------------------------------------------------

run_step "Rebooting bootloader" \
    fastboot -s "$FASTBOOT_SERIAL" reboot bootloader

# Wait for the device to disconnect and return to Fastboot.
FASTBOOT_SERIAL=''
require_fastboot

# ----------------------------------------------------------
# FLASH TWRP
# ----------------------------------------------------------

prompt_confirm \
    "$(msg warn_twrp)" \
    "$(msg ask_twrp)" \
    "TWRP"

run_step "Flashing TWRP" \
    fastboot -s "$FASTBOOT_SERIAL" flash boot_a "$TWRP_IMG"

# ----------------------------------------------------------
# FINISH
# ----------------------------------------------------------

set_status "COSMIC TEAM COMPLETED"

set_operation "All operations completed."
set_progress "SUCCESS"

ok "$(msg done)"

printf '\n'
printf '%sBackup directory:%s %s\n' "$CYAN" "$RESET" "$BACKUP"
printf '%sLog:%s %s\n' "$CYAN" "$RESET" "$LOG"

if [ -t 0 ]; then
    printf '\033[%d;1H\033[2K%s ' \
        "$TERM_ROWS" "$(msg press_enter_exit)"
    read -r _ || true
fi

exit 0
