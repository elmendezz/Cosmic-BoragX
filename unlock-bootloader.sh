#!/usr/bin/env sh
# ==========================================================
# COSMIC TEAM v3.0.11 (Version: 3.0.11)
# Moto E22 / E22i - borag / borago
# Integrated MTKClient + PROINFO patcher (POSIX sh/bash + alt-screen TUI)
#
# Changelog:
# v3.0.0 - Base single-shot 14-partition MTKClient backup flow.
# v3.0.8 - Removed awk -u, restored single-shot mtk.py r backup.
# v3.0.9 - Full EN/ES localization and single-line MTKClient filter.
# v3.0.10 - True single-line in-place rendering for backup, write,
#           and unlock (no usb_state_monitor cursor collisions).
# v3.0.11 - Alternate screen (no scroll), persistent 3-line banner,
#           scroll region locked below header, POSIX sh/bash safe,
#           single-line status updates, and fish wrapper support.
# ==========================================================

set -u

VERSION="3.0.11"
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

GREEN=''
RED=''
YELLOW=''
CYAN=''
RESET=''

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    GREEN=$(printf '\033[32m')
    RED=$(printf '\033[31m')
    YELLOW=$(printf '\033[33m')
    CYAN=$(printf '\033[36m')
    RESET=$(printf '\033[0m')
fi

# ----------------------------------------------------------
# Arguments
# ----------------------------------------------------------

usage() {
    cat <<'EOF'
COSMIC TEAM v3.0.11

Usage:
  ./unlock-bootloader.sh [-verbose] [-lang=es|en]

Options:
  -verbose       Complete live output (logged + single-line/region).
  -lang=es       Spanish.
  -lang=en       English.
  -h, --help     Help.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -verbose|--verbose|-v) VERBOSE=1 ;;
        -lang=es|--lang=es) LANGUAGE=es ;;
        -lang=en|--lang=en) LANGUAGE=en ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown argument: $1"; exit 2 ;;
    esac
    shift
done

# ----------------------------------------------------------
# Screen / Persistent Banner (No scroll)
# ----------------------------------------------------------

ALT_ACTIVE=0
STATUS_LINE="IDLE"

draw_banner() {
    [ -t 1 ] || return 0
    COLS=$(tput cols 2>/dev/null || echo 80)
    [ "$COLS" -lt 20 ] && COLS=20
    TITLE="COSMIC TEAM v${VERSION} | MOTO E22/E22i | ${STATUS_LINE}"
    printf '\0337\033[1;1H\033[2K%s%*s%s\n\033[2K%s\n\033[2K%s\0338' \
        "$CYAN" "-$COLS" "$TITLE" "$RESET" \
        "================================================================================" \
        "$STATUS_LINE"
}

enter_alt_screen() {
    [ -t 1 ] || return 0
    [ "$ALT_ACTIVE" -eq 1 ] && return 0
    ROWS=$(tput lines 2>/dev/null || echo 24)
    [ "$ROWS" -lt 8 ] && ROWS=8
    printf '\033[?1049h\033[?25l\033[4;%dr\033[4;1H' "$ROWS"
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

trap 'leave_alt_screen' EXIT INT TERM

# ----------------------------------------------------------
# Language
# ----------------------------------------------------------

msg() {
    KEY="$1"
    if [ "$LANGUAGE" = es ]; then
        case "$KEY" in
            banner) echo "Cosmic Team - Desbloqueo Moto E22 / E22i" ;;
            setup) echo "Preparando Cosmic..." ;;
            quiet_hint) echo "Modo 1 línea sin scroll. Usa -verbose para log completo." ;;
            verbose_hint) echo "VERBOSE ACTIVADO" ;;
            images) echo "Buscando imágenes..." ;;
            place_imgs) echo "Coloca las imágenes en:" ;;
            examples) echo "Ejemplos:" ;;
            press_enter_imgs) echo "Presiona ENTER cuando estén listas..." ;;
            apt) echo "Instalando dependencias..." ;;
            mtk) echo "Preparando mtkclient..." ;;
            da) echo "Descargando DA..." ;;
            usb) echo "Conecta el teléfono APAGADO manteniendo botones para BROM..." ;;
            detect) echo "Salida mtkclient en 1 línea..." ;;
            backup) echo "Respaldando 14 particiones..." ;;
            patch) echo "Parcheando proinfo..." ;;
            warn_patch) echo "Se escribirá proinfo_patched.bin en el teléfono." ;;
            ask_patch) echo "Escribe PATCH para continuar: " ;;
            write) echo "Escribiendo proinfo..." ;;
            warn_unlock) echo "Modificar seccfg puede provocar un factory reset." ;;
            ask_unlock) echo "Escribe UNLOCK para continuar: " ;;
            unlock) echo "Desbloqueando seccfg..." ;;
            fastboot_guide) echo "Desconecta USB y mantén Vol+ y Power hasta Fastboot." ;;
            fastboot_ready) echo "Presiona ENTER cuando estés listo... " ;;
            fastboot) echo "Esperando Fastboot..." ;;
            warn_lk) echo "Comprueba que CosmicLK corresponde a borag/borago." ;;
            ask_lk) echo "Escribe FLASH para continuar: " ;;
            lk) echo "Flasheando CosmicLK..." ;;
            warn_twrp) echo "Se reemplazará boot_a por TWRP." ;;
            ask_twrp) echo "Escribe TWRP para continuar: " ;;
            twrp) echo "Flasheando TWRP..." ;;
            cancelled) echo "Cancelado." ;;
            op_cancelled) echo "Operación cancelada." ;;
            no_continue) echo "No se continuarán las operaciones." ;;
            press_enter_exit) echo "Presiona ENTER para salir..." ;;
            done) echo "Proceso terminado correctamente." ;;
        esac
    else
        case "$KEY" in
            banner) echo "Cosmic Team - Moto E22 / E22i Bootloader Unlock" ;;
            setup) echo "Preparing Cosmic..." ;;
            quiet_hint) echo "Single-line no-scroll mode. Use -verbose for full log." ;;
            verbose_hint) echo "VERBOSE ENABLED" ;;
            images) echo "Searching images..." ;;
            place_imgs) echo "Place the images inside:" ;;
            examples) echo "Examples:" ;;
            press_enter_imgs) echo "Press ENTER once the images are in place..." ;;
            apt) echo "Installing dependencies..." ;;
            mtk) echo "Preparing mtkclient..." ;;
            da) echo "Downloading DA..." ;;
            usb) echo "Connect POWERED-OFF phone holding buttons for BROM..." ;;
            detect) echo "Single-line mtkclient output..." ;;
            backup) echo "Backing up 14 partitions..." ;;
            patch) echo "Patching proinfo..." ;;
            warn_patch) echo "proinfo_patched.bin will be written to the phone." ;;
            ask_patch) echo "Type PATCH to continue: " ;;
            write) echo "Writing proinfo..." ;;
            warn_unlock) echo "Modifying seccfg may trigger a factory reset." ;;
            ask_unlock) echo "Type UNLOCK to continue: " ;;
            unlock) echo "Unlocking seccfg..." ;;
            fastboot_guide) echo "Unplug USB and hold Vol Up + Power for Fastboot." ;;
            fastboot_ready) echo "Press ENTER once ready... " ;;
            fastboot) echo "Waiting for Fastboot..." ;;
            warn_lk) echo "Verify CosmicLK matches borag/borago." ;;
            ask_lk) echo "Type FLASH to continue: " ;;
            lk) echo "Flashing CosmicLK..." ;;
            warn_twrp) echo "boot_a will be replaced with TWRP." ;;
            ask_twrp) echo "Type TWRP to continue: " ;;
            twrp) echo "Flashing TWRP..." ;;
            cancelled) echo "Cancelled." ;;
            op_cancelled) echo "Operation cancelled." ;;
            no_continue) echo "Stopping further operations." ;;
            press_enter_exit) echo "Press ENTER to exit..." ;;
            done) echo "Process completed successfully." ;;
        esac
    fi
}

line_status() {
    printf '\r\033[2K%s' "$*"
}

ok()      { set_status "OK: $*";      line_status "${GREEN}[OK]${RESET} $*"; }
info()    { set_status "RUN: $*";     line_status "${CYAN}[*]${RESET} $*"; }
warn()    { set_status "WARN: $*";    line_status "${YELLOW}[!]${RESET} $*"; }
fail()    { set_status "ERR: $*";     line_status "${RED}[ERROR]${RESET} $*"; }

# ----------------------------------------------------------
# Terminal launcher (sh/bash safe)
# ----------------------------------------------------------

SELF=$(readlink -f "$0" 2>/dev/null || realpath "$0" 2>/dev/null || printf '%s' "$0")

launch_terminal() {
    [ "${COSMIC_IN_NEW_TERM:-0}" = 1 ] && return 1
    [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || return 1

    for TERM_BIN in x-terminal-emulator gnome-terminal xfce4-terminal mate-terminal konsole xterm; do
        if command -v "$TERM_BIN" >/dev/null 2>&1; then
            case "$TERM_BIN" in
                gnome-terminal)
                    gnome-terminal --title="Cosmic Team" -- env COSMIC_IN_NEW_TERM=1 sh "$SELF" "$@" >/dev/null 2>&1 &
                    ;;
                xfce4-terminal)
                    xfce4-terminal --hold --execute env COSMIC_IN_NEW_TERM=1 sh "$SELF" "$@" >/dev/null 2>&1 &
                    ;;
                konsole)
                    konsole --separate -e env COSMIC_IN_NEW_TERM=1 sh "$SELF" "$@" >/dev/null 2>&1 &
                    ;;
                *)
                    "$TERM_BIN" -e env COSMIC_IN_NEW_TERM=1 sh "$SELF" "$@" >/dev/null 2>&1 &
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

mkdir -p "$COSMIC" "$BACKUP" "$MTK" || exit 1
: > "$LOG"
: > "$STEP_LOG"

die() {
    fail "$*"
    warn "Log: $LOG"
    if [ -t 0 ]; then
        printf '\r\033[2K%s ' "$(msg press_enter_exit)"
        read -r _ || true
    fi
    exit 1
}

run_step_once() {
    LABEL="$1"
    shift
    info "$LABEL"
    : > "$STEP_LOG"

    "$@" >"$STEP_LOG" 2>&1 &
    CMD_PID=$!

    I=0
    SP='|/-\\'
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
        fail "$LABEL (exit $RC): ${LAST_ERR}"
        die "$(msg op_cancelled)"
    fi
    ok "$LABEL"
}

run_filtered_mtk() {
    RAW_FIFO=$(mktemp -u /tmp/cosmic_mtk.XXXXXX)
    mkfifo "$RAW_FIFO"

    tee -a "$STEP_LOG" < "$RAW_FIFO" >/dev/null &
    TEE_PID=$!

    awk -v cyan="$CYAN" -v yellow="$YELLOW" -v reset="$RESET" '
        function trim(s) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
        {
            line = trim($0)
            if (line == "") next
            if (match(line, /as [^[:space:]]+\/([^\/[:space:]]+)$/, m)) status = "Dumped " m[1]
            else if (match(line, /Dumping partition "([^"]+)"/, m)) status = "Dumping " m[1]
            else if (line ~ /DA hash mismatch/) status = "DA hash mismatch (continuing/retry)"
            else if (line ~ /Error on boot to send_data/) status = "Boot send_data warning"
            else if (line ~ /Waiting for PreLoader VCOM/) status = "Waiting PreLoader/BROM VCOM..."
            else if (line ~ /SOC_ID:/) status = "Handshake SOC_ID detected"
            else if (line ~ /All partitions were dumped/) status = "All partitions dumped"
            else {
                low = tolower(line)
                if (low !~ /port|brom|preloader|handshake|da|status|progress|wrote|read|dumped|partitions|done|error|disconnect|usb|libusb|timeout|failed/) next
                status = line
            }
            gsub(/[[:cntrl:]]/, " ", status)
            if (length(status) > 78) status = substr(status, 1, 75) "..."
            printf "\r\033[2K%s[mtk]%s %s", cyan, reset, status
            fflush()
        }
    ' < "$RAW_FIFO" &
    AWK_PID=$!

    "$@" >"$RAW_FIFO" 2>&1
    CMD_RC=$?

    wait "$TEE_PID" 2>/dev/null || true
    wait "$AWK_PID" 2>/dev/null || true
    rm -f "$RAW_FIFO"
    return "$CMD_RC"
}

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
        warn "mtkclient exit ($RC) attempt #$ATTEMPT. Re-listening..."
        ATTEMPT=$((ATTEMPT + 1))
        sleep 0.2
    done
}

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
            0) echo "you are in a bootloop now!" ;;
            1) echo "Great You Brick Your Motoputa E22" ;;
            2) echo "Hold Vol Up + Power!" ;;
            3) echo "Fastboot is taking a coffee break..." ;;
            *) echo "Still waiting for Fastboot..." ;;
        esac
    fi
}

wait_fastboot_forever() {
    LABEL="$1"
    N=0
    while true; do
        FB=$(fastboot devices 2>/dev/null | awk 'NR==1 {print $1}')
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

prompt_confirm() {
    WARN_TXT="$1"
    ASK_TXT="$2"
    EXPECTED="$3"
    warn "$WARN_TXT"
    printf '\r\033[2K%s' "$ASK_TXT"
    IFS= read -r CONFIRM || CONFIRM=""
    [ "$CONFIRM" = "$EXPECTED" ] || die "$(msg cancelled)"
}

# ----------------------------------------------------------
# Images
# ----------------------------------------------------------

set_status "IMAGES"
find_twrp() { find "$COSMIC" -maxdepth 1 -type f -iname '*twrp*.img' -print; }
find_lk()   { find "$COSMIC" -maxdepth 1 -type f -iname '*cosmiclk*.img' -print; }

select_image() {
    NAME="$1"
    RESULT="$2"
    COUNT=$(printf '%s\n' "$RESULT" | awk 'NF {n++} END {print n+0}')
    [ "$COUNT" -gt 0 ] || die "No $NAME image found in $COSMIC"
    [ "$COUNT" -eq 1 ] || die "Multiple $NAME images found."
    printf '%s\n' "$RESULT"
}

TWRP_FOUND=$(find_twrp)
LK_FOUND=$(find_lk)

if [ -z "$TWRP_FOUND" ] || [ -z "$LK_FOUND" ]; then
    warn "$(msg place_imgs) $COSMIC"
    printf '\r\033[2K%s ' "$(msg press_enter_imgs)"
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
# APT & MTKCLIENT & DA & UDEV
# ----------------------------------------------------------

export DEBIAN_FRONTEND=noninteractive
run_step "APT update" sudo apt-get update -qq
run_step "APT dependencies" sudo apt-get install -y -qq \
    git python3 python3-usb python3-serial python3-pycryptodome \
    python3-colorama python3-requests python3-pyelftools curl \
    android-tools-fastboot libusb-1.0-0 libusb-1.0-0-dev udev usbutils coreutils

export GIT_TERMINAL_PROMPT=0
if [ -d "$MTK/.git" ]; then
    run_step "Updating mtkclient" git -C "$MTK" pull --ff-only -q
else
    rm -rf "$MTK"
    run_step "Cloning mtkclient" git clone --depth=1 -q "$REPO" "$MTK"
fi
[ -s "$MTK/mtk.py" ] || die "mtk.py not found."

if [ ! -s "$MTK/DA_BORAG.bin" ]; then
    run_step "Downloading DA_BORAG.bin" curl -fLsS --retry 2 --connect-timeout 15 --max-time 240 "$DA_URL" -o "$MTK/DA_BORAG.bin"
fi
[ -s "$MTK/DA_BORAG.bin" ] || die "DA_BORAG.bin missing."
ok "DA_BORAG.bin ready."

sudo tee /etc/udev/rules.d/51-cosmic-mtk.rules >/dev/null <<'EOF'
SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="22b8", MODE="0666", GROUP="plugdev"
EOF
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
    sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" r "$PARTITIONS" "$FILES" --loader="$MTK/DA_BORAG.bin"

for NAME in boot_a boot_b vbmeta_a vbmeta_b vbmeta_system_a vbmeta_system_b vbmeta_vendor_a vbmeta_vendor_b nvdata nvcfg seccfg proinfo nvram logo; do
    [ -s "$BACKUP/$NAME.bin" ] || die "Backup missing: $NAME.bin"
done
ok "14 backups verified."

# ----------------------------------------------------------
# PROINFO PATCH
# ----------------------------------------------------------

python3 - "$BACKUP/proinfo.bin" "$MTK/proinfo_patched.bin" "$LANGUAGE" <<'PY'
from pathlib import Path
import shutil, sys

source = Path(sys.argv[1])
target = Path(sys.argv[2])
lang = sys.argv[3] if len(sys.argv) > 3 else "en"

if not source.is_file() or source.stat().st_size <= 0xCD9:
    raise SystemExit("Invalid proinfo")

shutil.copy2(source, target)
with target.open("r+b") as f:
    f.seek(0xCD9)
    orig = f.read(1)
    if orig == b"\x61":
        f.seek(0xCD9)
        f.write(b"\x62")
        f.flush()
    elif orig != b"\x62":
        raise SystemExit("Unexpected byte at 0xCD9")
PY
RC=$?
[ "$RC" -eq 0 ] || die "PROINFO patch failed."
ok "Patched PROINFO verified."

prompt_confirm "$(msg warn_patch)" "$(msg ask_patch)" "PATCH"
run_mtk_step "Writing PROINFO" sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" w proinfo "$MTK/proinfo_patched.bin" --loader="$MTK/DA_BORAG.bin"

prompt_confirm "$(msg warn_unlock)" "$(msg ask_unlock)" "UNLOCK"
run_mtk_step "Unlocking SECCFG" sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" da seccfg unlock --loader="$MTK/DA_BORAG.bin"

warn "$(msg fastboot_guide)"
if [ -t 0 ]; then
    printf '\r\033[2K%s' "$(msg fastboot_ready)"
    read -r _ || true
fi
FB=$(wait_fastboot_forever "$(msg fastboot)")
ok "Fastboot: $FB"

prompt_confirm "$(msg warn_lk)" "$(msg ask_lk)" "FLASH"
run_step "Flashing CosmicLK" fastboot flash lk_a "$LK_IMG"
run_step "Rebooting bootloader" fastboot reboot bootloader

FB=$(wait_fastboot_forever "$(msg fastboot)")
ok "Bootloader: $FB"

prompt_confirm "$(msg warn_twrp)" "$(msg ask_twrp)" "TWRP"
run_step "Flashing TWRP" fastboot flash boot_a "$TWRP_IMG"

ok "$(msg done) | Backup: $BACKUP | Log: $LOG"
if [ -t 0 ]; then
    printf '\r\033[2K%s ' "$(msg press_enter_exit)"
    read -r _ || true
fi
