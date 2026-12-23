#!/usr/bin/env bash
# ==========================================================
# COSMIC TEAM v3.0.8
# Moto E22 / E22i - borag / borago
# Integrated MTKClient + PROINFO patcher
#
# Changelog:
# v3.0.0 - Base single-shot 14-partition MTKClient backup flow.
# v3.0.6 - Plain sudo python3 mtk.py ... --loader=... with handshake retry.
# v3.0.7 - Separated Preloader (0e8d:2000) vs BROM (0e8d:0003) USB monitor,
#          started mtkclient before device connection, switched backup to
#          rl directory output with per-partition verification, kept
#          -verbose and -lang=es/en localization.
# v3.0.8 - Removed awk -u (uses stdbuf -oL with fallback), restored
#          single-shot mtk.py r backup for mtkclient compatibility, and
#          added PYTHONUNBUFFERED=1 on MTKClient invocations.
# ==========================================================

set -u

VERSION="3.0.8"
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
    GREEN=$'\033[32m'
    RED=$'\033[31m'
    YELLOW=$'\033[33m'
    CYAN=$'\033[36m'
    RESET=$'\033[0m'
fi

# ----------------------------------------------------------
# Arguments
# ----------------------------------------------------------

usage() {
    cat <<'EOF'
COSMIC TEAM v3.0.8

Usage:
  ./unlock-bootloader.sh [-verbose] [-lang=es|en]

Options:
  -verbose       Complete live output.
  -lang=es       Spanish.
  -lang=en       English.
  -h, --help     Help.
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
            echo "Unknown argument: $1"
            exit 2
            ;;
    esac
    shift
done

# ----------------------------------------------------------
# Language
# ----------------------------------------------------------

msg() {
    KEY="$1"

    if [ "$LANGUAGE" = es ]; then
        case "$KEY" in
            banner) echo "Cosmic Team - Desbloqueo Moto E22 / E22i" ;;
            setup) echo "Preparando Cosmic..." ;;
            images) echo "Buscando imágenes..." ;;
            apt) echo "Instalando dependencias..." ;;
            mtk) echo "Preparando mtkclient..." ;;
            da) echo "Descargando DA..." ;;
            usb) echo "Conecta el teléfono APAGADO manteniendo botones para BROM (mtkclient ya está escuchando)..." ;;
            detect) echo "Monitoreando USB (Preloader 0e8d:2000 vs BROM 0e8d:0003) y salida de mtkclient..." ;;
            backup) echo "Respaldando 14 particiones..." ;;
            patch) echo "Parcheando proinfo..." ;;
            write) echo "Escribiendo proinfo..." ;;
            unlock) echo "Desbloqueando seccfg..." ;;
            fastboot_guide) echo "Desconecta el cable USB y mantén presionados Volumen Arriba + Power hasta entrar a Fastboot (suéltalos al entrar)." ;;
            fastboot) echo "Esperando Fastboot (sin límite de tiempo)..." ;;
            lk) echo "Flasheando CosmicLK..." ;;
            twrp) echo "Flasheando TWRP..." ;;
            done) echo "Proceso terminado correctamente." ;;
        esac
    else
        case "$KEY" in
            banner) echo "Cosmic Team - Moto E22 / E22i Bootloader Unlock" ;;
            setup) echo "Preparing Cosmic..." ;;
            images) echo "Searching images..." ;;
            apt) echo "Installing dependencies..." ;;
            mtk) echo "Preparing mtkclient..." ;;
            da) echo "Downloading DA..." ;;
            usb) echo "Connect the POWERED-OFF phone holding buttons for BROM (mtkclient is already listening)..." ;;
            detect) echo "Monitoring USB (Preloader 0e8d:2000 vs BROM 0e8d:0003) and mtkclient output..." ;;
            backup) echo "Backing up 14 partitions..." ;;
            patch) echo "Patching proinfo..." ;;
            write) echo "Writing proinfo..." ;;
            unlock) echo "Unlocking seccfg..." ;;
            fastboot_guide) echo "Unplug the USB cable and hold Volume Up + Power until Fastboot appears (release them once in Fastboot)." ;;
            fastboot) echo "Waiting for Fastboot (no timeout)..." ;;
            lk) echo "Flashing CosmicLK..." ;;
            twrp) echo "Flashing TWRP..." ;;
            done) echo "Process completed successfully." ;;
        esac
    fi
}

ok() {
    printf '%s[OK]%s %s\n' "$GREEN" "$RESET" "$*"
}

info() {
    printf '%s[*]%s %s\n' "$CYAN" "$RESET" "$*"
}

warn() {
    printf '%s[!]%s %s\n' "$YELLOW" "$RESET" "$*"
}

fail() {
    printf '%s[ERROR]%s %s\n' "$RED" "$RESET" "$*" >&2
}

# ----------------------------------------------------------
# Terminal launcher
# ----------------------------------------------------------

SELF="$(readlink -f "$0" 2>/dev/null || realpath "$0" 2>/dev/null || printf '%s' "$0")"

launch_terminal() {
    [ "${COSMIC_IN_NEW_TERM:-0}" = 1 ] && return 1
    [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || return 1

    if command -v x-terminal-emulator >/dev/null 2>&1; then
        x-terminal-emulator -e \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec bash "$@"' \
            bash "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v gnome-terminal >/dev/null 2>&1; then
        gnome-terminal --title="Cosmic Team" -- \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec bash "$@"' \
            bash "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v xfce4-terminal >/dev/null 2>&1; then
        xfce4-terminal --hold --execute \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec bash "$@"' \
            bash "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v mate-terminal >/dev/null 2>&1; then
        mate-terminal -- \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec bash "$@"' \
            bash "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v konsole >/dev/null 2>&1; then
        konsole --separate -e \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec bash "$@"' \
            bash "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v xterm >/dev/null 2>&1; then
        xterm -T "Cosmic Team" -e \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec bash "$@"' \
            bash "$SELF" "$@" >/dev/null 2>&1 &
        return 0
    fi

    return 1
}

if [ "${COSMIC_IN_NEW_TERM:-0}" != 1 ]; then
    if launch_terminal "$@"; then
        exit 0
    fi
fi

clear 2>/dev/null || true

# ----------------------------------------------------------
# Directories
# ----------------------------------------------------------

mkdir -p "$COSMIC" "$BACKUP" "$MTK" || exit 1

touch "$LOG"
touch "$STEP_LOG"

# ----------------------------------------------------------
# Error handler
# ----------------------------------------------------------

die() {
    fail "$*"
    echo
    warn "Log: $LOG"
    warn "No se continuarán las operaciones."

    if [ -t 0 ]; then
        read -r -p "Presiona ENTER para salir..." _ || true
    fi

    exit 1
}

# ----------------------------------------------------------
# USB State Monitor (informational only; never gates mtkclient)
# ----------------------------------------------------------

usb_state_monitor() {
    LAST_STATE=""
    while true; do
        LSUSB_OUT="$(lsusb 2>/dev/null || true)"
        STATE=""
        if printf '%s\n' "$LSUSB_OUT" | grep -qi '0e8d:0003'; then
            STATE="BROM (0e8d:0003)"
        elif printf '%s\n' "$LSUSB_OUT" | grep -qi '0e8d:2000'; then
            STATE="PRELOADER (0e8d:2000 - NOT BROM)"
        fi

        if [ -n "$STATE" ] && [ "$STATE" != "$LAST_STATE" ]; then
            if [ "$LANGUAGE" = es ]; then
                printf '\r\033[K%s[USB]%s Estado detectado: %s\n' "$YELLOW" "$RESET" "$STATE"
            else
                printf '\r\033[K%s[USB]%s Detected state: %s\n' "$YELLOW" "$RESET" "$STATE"
            fi
            LAST_STATE="$STATE"
        fi
        sleep 0.5
    done
}

# ----------------------------------------------------------
# Quiet / verbose live command runner
# ----------------------------------------------------------

run_step_once() {
    LABEL="$1"
    shift

    info "$LABEL"

    : > "$STEP_LOG"

    "$@" >"$STEP_LOG" 2>&1 &
    CMD_PID=$!

    if [ "$VERBOSE" -eq 1 ]; then
        tail -n 0 -f "$STEP_LOG" &
        TAIL_PID=$!

        wait "$CMD_PID"
        RC=$?

        kill "$TAIL_PID" 2>/dev/null || true
        wait "$TAIL_PID" 2>/dev/null || true
    else
        (
            SPINNER='|/-\'
            I=0

            while kill -0 "$CMD_PID" 2>/dev/null; do
                CHAR="${SPINNER:$((I % 4)):1}"
                printf '\r%s[%s]%s' "$CYAN" "$CHAR" "$RESET"
                sleep 0.15
                I=$((I + 1))
            done
        ) &
        SPINNER_PID=$!

        wait "$CMD_PID"
        RC=$?

        kill "$SPINNER_PID" 2>/dev/null || true
        wait "$SPINNER_PID" 2>/dev/null || true

        printf '\r\033[K'
    fi

    cat "$STEP_LOG" >> "$LOG"
    return "$RC"
}

run_step() {
    LABEL="$1"
    shift

    run_step_once "$LABEL" "$@"
    RC=$?

    if [ "$RC" -ne 0 ]; then
        fail "$LABEL (exit $RC)"
        echo "----- ERROR -----"
        tail -n 35 "$STEP_LOG"
        die "Operación cancelada."
    fi

    ok "$LABEL"
}

run_filtered_mtk() {
    if command -v stdbuf >/dev/null 2>&1; then
        "$@" 2>&1 | stdbuf -oL awk '
            BEGIN { IGNORECASE = 1 }
            /port|brom|preloader|handshake|da|status|progress|error|disconnect|usb|libusb|timeout|failed|done|wrote|read|partitions/ {
                print "[mtk] " $0
                fflush()
            }
        ' | tee -a "$STEP_LOG"
        return "${PIPESTATUS[0]}"
    fi

    "$@" 2>&1 | tee -a "$STEP_LOG"
    return "${PIPESTATUS[0]}"
}

# Starts mtkclient first and keeps monitoring USB state in parallel.
# Retries automatically if handshake/connection drops before completion.
run_mtk_step() {
    LABEL="$1"
    shift
    ATTEMPT=1

    msg usb
    msg detect

    while true; do
        : > "$STEP_LOG"

        usb_state_monitor &
        MON_PID=$!

        if [ "$VERBOSE" -eq 1 ]; then
            "$@" 2>&1 | tee -a "$STEP_LOG"
            RC=${PIPESTATUS[0]}
        else
            run_filtered_mtk "$@"
            RC=$?
        fi

        kill "$MON_PID" 2>/dev/null || true
        wait "$MON_PID" 2>/dev/null || true

        cat "$STEP_LOG" >> "$LOG"

        if [ "$RC" -eq 0 ]; then
            if grep -qiE 'preloader' "$STEP_LOG" && ! grep -qiE 'brom|handshake|da ok|protection|status' "$STEP_LOG"; then
                warn "Only Preloader activity appeared without confirmed handshake; retrying..."
            else
                ok "$LABEL"
                return 0
            fi
        fi

        warn "mtkclient exited ($RC) on attempt #$ATTEMPT. Re-listening for next BROM/handshake window..."
        ATTEMPT=$((ATTEMPT + 1))
        sleep 0.2
    done
}

# ----------------------------------------------------------
# Fastboot jokes (no timeout)
# ----------------------------------------------------------

random_fastboot_joke() {
    if [ "$LANGUAGE" = es ]; then
        JOKES=(
            "¿Ya te dio bootloop o todavía ni empieza?"
            "¡Felicidades, brickeaste tu Motoputa E22!"
            "El cable ya se cansó de esperar, ¿sí apretaste Vol+ y Power?"
            "Modo Fastboot jugando a las escondidas con tu E22..."
            "Si huele a quemado no era el script... bueno, quizá sí."
        )
    else
        JOKES=(
            "you are in a bootloop now!"
            "Great You Brick Your Motoputa E22"
            "Fastboot is taking a coffee break, hold Vol Up + Power!"
            "Still waiting... did the E22 just enter the backrooms?"
            "Plot twist: the real fastboot was the bricks we made along the way."
        )
    fi

    IDX=$((RANDOM % ${#JOKES[@]}))
    printf '%s' "${JOKES[$IDX]}"
}

wait_fastboot_forever() {
    LABEL="$1"
    N=0
    FB=""

    info "$LABEL"

    while true; do
        FB="$(fastboot devices 2>/dev/null | awk 'NR==1 {print $1}')"

        if [ -n "$FB" ]; then
            printf '\r\033[K'
            echo "$FB"
            return 0
        fi

        if [ $((N % 8)) -eq 0 ]; then
            JOKE="$(random_fastboot_joke)"
            printf '\r\033[K%s[%02ds]%s %s' "$YELLOW" "$N" "$RESET" "$JOKE"
        else
            printf '\r%sWaiting for Fastboot: %02ds%s' "$CYAN" "$N" "$RESET"
        fi

        sleep 1
        N=$((N + 1))
    done
}

# ----------------------------------------------------------
# Header
# ----------------------------------------------------------

echo
printf '%s\n' "$CYAN"
echo "  ============================================"
echo "       COSMIC TEAM v$VERSION"
echo "       MOTO E22 / E22i"
echo "  ============================================"
printf '%s\n' "$RESET"

msg setup
ok "$COSMIC"

if [ "$VERBOSE" -eq 1 ]; then
    warn "VERBOSE ACTIVADO"
else
    info "Modo silencioso con filtro mtkclient. Usa -verbose para ver todo."
fi

# ----------------------------------------------------------
# Images
# ----------------------------------------------------------

msg images

find_twrp() {
    find "$COSMIC" -maxdepth 1 -type f -iname '*twrp*.img' -print
}

find_lk() {
    find "$COSMIC" -maxdepth 1 -type f -iname '*cosmiclk*.img' -print
}

select_image() {
    NAME="$1"
    RESULT="$2"

    COUNT="$(printf '%s\n' "$RESULT" | awk 'NF {n++} END {print n+0}')"

    [ "$COUNT" -gt 0 ] || die "No se encontró $NAME en $COSMIC"

    [ "$COUNT" -eq 1 ] || {
        printf '%s\n' "$RESULT"
        die "Hay varias imágenes $NAME. Deja solamente una."
    }

    printf '%s\n' "$RESULT"
}

TWRP_FOUND="$(find_twrp)"
LK_FOUND="$(find_lk)"

if [ -z "$TWRP_FOUND" ] || [ -z "$LK_FOUND" ]; then
    echo
    warn "Coloca las imágenes en:"
    echo "$COSMIC"
    echo
    echo "Ejemplos:"
    echo "  TWRP-3.7.0.img"
    echo "  CosmicLK_V1.img"
    echo
    read -r -p "Presiona ENTER cuando estén listas..." _

    TWRP_FOUND="$(find_twrp)"
    LK_FOUND="$(find_lk)"
fi

TWRP_IMG="$(select_image TWRP "$TWRP_FOUND")"
LK_IMG="$(select_image CosmicLK "$LK_FOUND")"

[ -s "$TWRP_IMG" ] || die "TWRP vacío."
[ -s "$LK_IMG" ] || die "CosmicLK vacío."

ok "TWRP: $(basename "$TWRP_IMG")"
ok "LK: $(basename "$LK_IMG")"

# ----------------------------------------------------------
# APT
# ----------------------------------------------------------

msg apt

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

msg mtk

export GIT_TERMINAL_PROMPT=0

if [ -d "$MTK/.git" ]; then
    run_step "Updating mtkclient" \
        git -C "$MTK" pull --ff-only -q
else
    rm -rf "$MTK"
    run_step "Cloning mtkclient" \
        git clone --depth=1 -q "$REPO" "$MTK"
fi

[ -s "$MTK/mtk.py" ] || die "mtk.py not found."

# ----------------------------------------------------------
# Download DA
# ----------------------------------------------------------

msg da

if [ ! -s "$MTK/DA_BORAG.bin" ]; then
    run_step "Downloading DA_BORAG.bin" \
        curl -fLsS --retry 2 \
        --connect-timeout 15 \
        --max-time 240 \
        "$DA_URL" -o "$MTK/DA_BORAG.bin"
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

sudo chmod 644 /etc/udev/rules.d/51-cosmic-mtk.rules
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=usb

ok "USB rules installed."

sudo -v || true

# ----------------------------------------------------------
# BACKUP - EXACT 14 PARTITIONS (SINGLE-SHOT r)
# ----------------------------------------------------------

msg backup

PARTITIONS="boot_a,boot_b,vbmeta_a,vbmeta_b,vbmeta_system_a,vbmeta_system_b,vbmeta_vendor_a,vbmeta_vendor_b,nvdata,nvcfg,seccfg,proinfo,nvram,logo"

FILES="$BACKUP/boot_a.bin,$BACKUP/boot_b.bin,$BACKUP/vbmeta_a.bin,$BACKUP/vbmeta_b.bin,$BACKUP/vbmeta_system_a.bin,$BACKUP/vbmeta_system_b.bin,$BACKUP/vbmeta_vendor_a.bin,$BACKUP/vbmeta_vendor_b.bin,$BACKUP/nvdata.bin,$BACKUP/nvcfg.bin,$BACKUP/seccfg.bin,$BACKUP/proinfo.bin,$BACKUP/nvram.bin,$BACKUP/logo.bin"

run_mtk_step "Backing up 14 partitions" \
    sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" r "$PARTITIONS" "$FILES" \
    --loader="$MTK/DA_BORAG.bin"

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
ok "$BACKUP"

# ----------------------------------------------------------
# INTEGRATED PROINFO PATCHER
# ----------------------------------------------------------

msg patch

python3 - "$BACKUP/proinfo.bin" "$MTK/proinfo_patched.bin" "$LANGUAGE" <<'PY'
from pathlib import Path
import shutil
import sys

source = Path(sys.argv[1])
target = Path(sys.argv[2])
lang = sys.argv[3] if len(sys.argv) > 3 else "en"

if not source.is_file():
    raise SystemExit("Missing original proinfo.bin")

if source.stat().st_size <= 0xCD9:
    raise SystemExit("Invalid proinfo size")

# Original backup is NEVER modified.
shutil.copy2(source, target)

with target.open("r+b") as f:
    f.seek(0xCD9)
    original = f.read(1)

    print("Original byte:", original.hex())

    if original == b"\x62":
        print()
        if lang == "es":
            print("  ¿Lo parcheaste antes? 😏")
            print("  PROINFO ya estaba parcheado.")
            print("  No se realizarán modificaciones adicionales.")
        else:
            print("  Did you patch it before? 😏")
            print("  PROINFO was already patched.")
            print("  No additional changes will be made.")

    elif original == b"\x61":
        f.seek(0xCD9)
        f.write(b"\x62")
        f.flush()

        if lang == "es":
            print("PROINFO parcheado y verificado.")
        else:
            print("PROINFO patched and verified.")

    else:
        raise SystemExit(
            "Unexpected byte at 0xCD9. Expected 0x61 or 0x62. "
            "No flash operation will be performed."
        )

with target.open("rb") as f:
    f.seek(0xCD9)
    if f.read(1) != b"\x62":
        raise SystemExit("Patch verification failed.")
PY

RC=$?

[ "$RC" -eq 0 ] || die "PROINFO patch failed."

[ -s "$MTK/proinfo_patched.bin" ] || die "Patched PROINFO missing."

ok "Original backup preserved."
ok "Patched PROINFO verified."

# ----------------------------------------------------------
# WRITE PROINFO
# ----------------------------------------------------------

echo
warn "Se escribirá proinfo_patched.bin en el teléfono."
read -r -p "Escribe PATCH para continuar: " CONFIRM

[ "$CONFIRM" = PATCH ] || die "Cancelled."

msg write

run_mtk_step "Writing PROINFO" \
    sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" w proinfo \
    "$MTK/proinfo_patched.bin" \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# SECCFG UNLOCK
# ----------------------------------------------------------

echo
warn "La modificación de seccfg puede provocar un factory reset."
read -r -p "Escribe UNLOCK para continuar: " CONFIRM

[ "$CONFIRM" = UNLOCK ] || die "Cancelled."

msg unlock

run_mtk_step "Unlocking SECCFG" \
    sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" da seccfg unlock \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# FASTBOOT
# ----------------------------------------------------------

echo
warn "$(msg fastboot_guide)"
if [ -t 0 ]; then
    read -r -p "Press ENTER once ready to wait for Fastboot... " _ || true
fi

FB="$(wait_fastboot_forever "$(msg fastboot)")"

ok "Fastboot: $FB"

# ----------------------------------------------------------
# FLASH LK
# ----------------------------------------------------------

echo
warn "Comprueba que CosmicLK corresponde a borag/borago."
read -r -p "Escribe FLASH para continuar: " CONFIRM

[ "$CONFIRM" = FLASH ] || die "Cancelled."

msg lk

run_step "Flashing CosmicLK" \
    fastboot flash lk_a "$LK_IMG"

run_step "Rebooting bootloader" \
    fastboot reboot bootloader

# Wait again (no timeout).

FB="$(wait_fastboot_forever "$(msg fastboot)")"

ok "Bootloader detected again: $FB"

# ----------------------------------------------------------
# FLASH TWRP
# ----------------------------------------------------------

echo
warn "Se reemplazará boot_a por la imagen TWRP."
read -r -p "Escribe TWRP para continuar: " CONFIRM

[ "$CONFIRM" = TWRP ] || die "Cancelled."

msg twrp

run_step "Flashing TWRP" \
    fastboot flash boot_a "$TWRP_IMG"

# ----------------------------------------------------------
# SUCCESS
# ----------------------------------------------------------

echo
printf '%s\n' "$GREEN"
echo "============================================"
echo "       COSMIC TEAM v$VERSION"
echo "       SUCCESS!"
echo "============================================"
printf '%s\n' "$RESET"

ok "$(msg done)"
ok "Backup: $BACKUP"
ok "Log: $LOG"

echo

if [ -t 0 ]; then
    read -r -p "Presiona ENTER para salir..." _
fi
