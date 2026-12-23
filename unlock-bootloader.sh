#!/usr/bin/env bash
# ==========================================================
# COSMIC TEAM v3.0.4
# Moto E22 / E22i - borag / borago
# MTKClient + Integrated PROINFO patcher
#
# Changelog:
# v3.0.1 - Base unlock script for Moto E22 / E22i (borag/borago).
# v3.0.2 - Added backup progress bar, verbose logs, and udev rules.
# v3.0.3 - Localized PROINFO already-patched easter egg (EN/ES),
#          added unplug + Vol Up + Power prompt after seccfg unlock,
#          and removed Fastboot timeouts in favor of random EN/ES jokes.
# v3.0.4 - Distinguishes Preloader (0e8d:2000) vs BROM (0e8d:0003) in
#          detection and adds automatic retries on USB disconnect during
#          partition backups.
# ==========================================================

set -u

VERSION="3.0.4"

REPO="https://github.com/bkerler/mtkclient.git"
DA_URL="https://github.com/elmendezz/Cosmic-BoragX/releases/download/da-v1/DA_BORAG.bin"

COSMIC="${COSMIC_WORK_DIR:-$HOME/Cosmic}"
BACKUP="$COSMIC/backup"
MTK="$COSMIC/mtkclient"

LOG="$COSMIC/unlock-bootloader.log"
STEP_LOG="$COSMIC/step.log"

VERBOSE=0
LANGUAGE="en"
LANG_OVERRIDE=0

# ----------------------------------------------------------
# LANGUAGE DETECTION
# ----------------------------------------------------------

LANG_SOURCES=""

for FILE in /etc/default/locale /etc/locale.conf; do
    if [ -r "$FILE" ]; then
        LANG_SOURCES="$LANG_SOURCES $(grep -E '^(LANGUAGE|LC_ALL|LC_MESSAGES|LANG)=' "$FILE" | cut -d= -f2- | tr -d '"' | tr ':' ' ')"
    fi
done

LANG_SOURCES="$LANG_SOURCES ${LANGUAGE:-} ${LC_ALL:-} ${LC_MESSAGES:-} ${LANG:-}"

# Detect Spanish in any available locale source.
for CANDIDATE in $LANG_SOURCES; do
    CANDIDATE="$(printf '%s' "$CANDIDATE" | tr '[:upper:]' '[:lower:]')"

    case "$CANDIDATE" in
        es|es_*|es-*)
            LANGUAGE="es"
            break
            ;;
    esac
done

# English is the default.

# ----------------------------------------------------------
# ARGUMENTS
# ----------------------------------------------------------

usage() {
    cat <<'EOF'
COSMIC TEAM v3.0.4

Usage:
  ./unlock-bootloader.sh [-verbose] [-lang=es|en]

Options:
  -verbose       Show complete live MTKClient output.
  -lang=es       Force Spanish.
  -lang=en       Force English.
  -h, --help     Show help.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -verbose|--verbose|-v)
            VERBOSE=1
            ;;
        -lang=es|--lang=es)
            LANGUAGE="es"
            LANG_OVERRIDE=1
            ;;
        -lang=en|--lang=en)
            LANGUAGE="en"
            LANG_OVERRIDE=1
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
# COLORS
# ----------------------------------------------------------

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
# MESSAGES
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
            usb) echo "Conecta el teléfono APAGADO en modo BROM." ;;
            detect) echo "Detectando dispositivo MediaTek..." ;;
            backup) echo "Respaldando 14 particiones..." ;;
            patch) echo "Parcheando proinfo..." ;;
            write) echo "Escribiendo proinfo..." ;;
            unlock) echo "Desbloqueando seccfg..." ;;
            fastboot_guide) echo "Desconecta el cable USB y mantén presionados Volumen Arriba + Power hasta entrar a Fastboot (suéltalos al entrar)." ;;
            fastboot) echo "Esperando Fastboot (sin límite de tiempo)..." ;;
            lk) echo "Flasheando CosmicLK..." ;;
            twrp) echo "Flasheando TWRP..." ;;
            done) echo "Proceso completado correctamente." ;;
        esac
    else
        case "$KEY" in
            banner) echo "Cosmic Team - Moto E22 / E22i Bootloader Unlock" ;;
            setup) echo "Preparing Cosmic..." ;;
            images) echo "Searching images..." ;;
            apt) echo "Installing dependencies..." ;;
            mtk) echo "Preparing mtkclient..." ;;
            da) echo "Downloading DA..." ;;
            usb) echo "Connect the POWERED-OFF phone in BROM mode." ;;
            detect) echo "Detecting MediaTek device..." ;;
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
# FASTBOOT JOKES (NO TIMEOUT)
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
# TERMINAL LAUNCHER
# ----------------------------------------------------------

SELF="$(readlink -f "$0" 2>/dev/null || realpath "$0" 2>/dev/null || printf '%s' "$0")"

launch_terminal() {
    [ "${COSMIC_IN_NEW_TERM:-0}" = 1 ] && return 1
    [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || return 1

    if command -v gnome-terminal >/dev/null 2>&1; then
        gnome-terminal --title="Cosmic Team v$VERSION" -- \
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

    elif command -v x-terminal-emulator >/dev/null 2>&1; then
        x-terminal-emulator -e \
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
# DIRECTORIES
# ----------------------------------------------------------

mkdir -p "$COSMIC" "$BACKUP" "$MTK" || exit 1

touch "$LOG" "$STEP_LOG"

# ----------------------------------------------------------
# ERROR HANDLER
# ----------------------------------------------------------

die() {
    fail "$*"
    echo
    warn "Log: $LOG"
    warn "No se continuará con las siguientes operaciones."

    if [ -t 0 ]; then
        read -r -p "Presiona ENTER para salir..." _ || true
    fi

    exit 1
}

# ----------------------------------------------------------
# LIVE COMMAND EXECUTOR
# ----------------------------------------------------------

run_step() {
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

    if [ "$RC" -ne 0 ]; then
        fail "$LABEL (exit $RC)"
        echo "----- ERROR -----"
        tail -n 35 "$STEP_LOG"
        die "Operación cancelada."
    fi

    ok "$LABEL"
}

# ----------------------------------------------------------
# BACKUP PROGRESS BAR
# ----------------------------------------------------------

backup_progress() {
    DONE="$1"
    TOTAL="$2"
    PERCENT=$((DONE * 100 / TOTAL))
    WIDTH=30
    FILLED=$((PERCENT * WIDTH / 100))
    EMPTY=$((WIDTH - FILLED))

    BAR="$(printf '%*s' "$FILLED" '' | tr ' ' '#')"
    BAR="$BAR$(printf '%*s' "$EMPTY" '')"

    printf '\r%sBACKUP [%s] %3d%% (%d/%d)%s' \
        "$CYAN" "$BAR" "$PERCENT" "$DONE" "$TOTAL" "$RESET"

    if [ "$DONE" -eq "$TOTAL" ]; then
        printf '\n'
    fi
}

# ----------------------------------------------------------
# BACKUP SINGLE PARTITION (WITH RETRY ON DISCONNECT)
# ----------------------------------------------------------

backup_partition() {
    PART="$1"
    DEST="$BACKUP/$PART.bin"
    MAX_TRIES=3
    TRY=1

    while [ "$TRY" -le "$MAX_TRIES" ]; do
        info "Reading $PART (attempt $TRY/$MAX_TRIES)..."

        : > "$STEP_LOG"

        python3 "$MTK/mtk.py" r "$PART" "$DEST" \
            --loader="$MTK/DA_BORAG.bin" \
            >"$STEP_LOG" 2>&1 &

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
                    printf '\r%s[%s]%s Reading %s...' \
                        "$CYAN" "$CHAR" "$RESET" "$PART"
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

        if [ "$RC" -eq 0 ] && [ -s "$DEST" ]; then
            ok "$PART saved."
            return 0
        fi

        if grep -qiE 'device disconnected|usb|protocol error' "$STEP_LOG" && [ "$TRY" -lt "$MAX_TRIES" ]; then
            warn "USB disconnected reading $PART. Retrying in 2s..."
            rm -f "$DEST"
            sleep 2
            TRY=$((TRY + 1))
            continue
        fi

        fail "Failed reading $PART (exit $RC)"
        tail -n 35 "$STEP_LOG"
        die "Backup interrupted."
    done
}

# ----------------------------------------------------------
# HEADER
# ----------------------------------------------------------

echo
printf '%s' "$CYAN"
echo "  ============================================"
echo "          COSMIC TEAM v$VERSION"
echo "          MOTO E22 / E22i"
echo "  ============================================"
printf '%s' "$RESET"

msg setup
ok "$COSMIC"

if [ "$VERBOSE" -eq 1 ]; then
    warn "VERBOSE ENABLED"
else
    info "Quiet mode. Use -verbose for complete logs."
fi

info "Language: $LANGUAGE"

# ----------------------------------------------------------
# IMAGE DETECTION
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

    [ "$COUNT" -gt 0 ] || die "No $NAME image found in $COSMIC"

    [ "$COUNT" -eq 1 ] || {
        printf '%s\n' "$RESULT"
        die "Multiple $NAME images found. Keep only one."
    }

    printf '%s\n' "$RESULT"
}

TWRP_FOUND="$(find_twrp)"
LK_FOUND="$(find_lk)"

if [ -z "$TWRP_FOUND" ] || [ -z "$LK_FOUND" ]; then
    echo
    warn "Coloca las imágenes dentro de:"
    echo "$COSMIC"
    echo
    echo "Ejemplos:"
    echo "  TWRP-3.7.0.img"
    echo "  CosmicLK_V1.img"
    echo

    read -r -p "Presiona ENTER cuando estén colocadas..." _

    TWRP_FOUND="$(find_twrp)"
    LK_FOUND="$(find_lk)"
fi

TWRP_IMG="$(select_image TWRP "$TWRP_FOUND")"
LK_IMG="$(select_image CosmicLK "$LK_FOUND")"

[ -s "$TWRP_IMG" ] || die "TWRP image is empty."
[ -s "$LK_IMG" ] || die "CosmicLK image is empty."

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
    usbutils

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

[ -s "$MTK/mtk.py" ] || die "mtk.py missing."

# ----------------------------------------------------------
# DA DOWNLOAD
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
# UDEV RULES
# ----------------------------------------------------------

sudo tee /etc/udev/rules.d/51-cosmic-mtk.rules >/dev/null <<'EOF'
SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="22b8", MODE="0666", GROUP="plugdev"
EOF

sudo chmod 644 /etc/udev/rules.d/51-cosmic-mtk.rules

sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=usb

ok "USB rules installed."

# ----------------------------------------------------------
# BROM DETECTION
# ----------------------------------------------------------

detect_mtk() {
    lsusb 2>/dev/null | grep -iE 'ID 0e8d:(0003|2000)' || true
}

wait_mtk() {
    msg usb
    msg detect

    N=0
    WARNED_PRELOADER=0

    while [ "$N" -lt 90 ]; do
        FOUND="$(detect_mtk)"

        if [ -n "$FOUND" ]; then
            if printf '%s' "$FOUND" | grep -qi '0e8d:2000'; then
                if [ "$WARNED_PRELOADER" -eq 0 ]; then
                    echo
                    warn "Detected Preloader (0e8d:2000), NOT BROM (0e8d:0003). Handshake may disconnect."
                    WARNED_PRELOADER=1
                fi
            else
                echo
                ok "MediaTek BROM detected:"
                echo "$FOUND"
                return 0
            fi
        fi

        printf '\rWaiting for BROM: %02ds' "$N"
        sleep 1
        N=$((N + 1))
    done

    if [ -n "${FOUND:-}" ]; then
        echo
        warn "Proceeding with detected MediaTek device:"
        echo "$FOUND"
        return 0
    fi

    echo
    die "No MediaTek device detected."
}

# ----------------------------------------------------------
# EXACT BACKUP LIST - 14 PARTITIONS
# ----------------------------------------------------------

msg backup

PARTITIONS=(
    boot_a
    boot_b
    vbmeta_a
    vbmeta_b
    vbmeta_system_a
    vbmeta_system_b
    vbmeta_vendor_a
    vbmeta_vendor_b
    nvdata
    nvcfg
    seccfg
    proinfo
    nvram
    logo
)

TOTAL="${#PARTITIONS[@]}"
DONE=0

wait_mtk

echo
backup_progress 0 "$TOTAL"

for PART in "${PARTITIONS[@]}"; do

    backup_partition "$PART"

    DONE=$((DONE + 1))

    backup_progress "$DONE" "$TOTAL"

done

echo
ok "All $TOTAL backups verified."
ok "Backup directory: $BACKUP"

# ----------------------------------------------------------
# PROINFO PATCHER - INTEGRATED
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

# Never modify the original backup.
shutil.copy2(source, target)

with target.open("r+b") as f:
    f.seek(0xCD9)
    original = f.read(1)

    print(f"Original byte: 0x{original.hex()}")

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
            print("PROINFO parcheado correctamente.")
        else:
            print("PROINFO patched successfully.")

    else:
        raise SystemExit(
            f"Unexpected byte 0x{original.hex()} at 0xCD9. "
            "Expected 0x61 or 0x62. Aborting."
        )

# Verify the resulting file.
with target.open("rb") as f:
    f.seek(0xCD9)
    result = f.read(1)

if result != b"\x62":
    raise SystemExit("PROINFO verification failed.")

print("PROINFO verification: OK")
PY

RC=$?

[ "$RC" -eq 0 ] || die "PROINFO patch failed."

[ -s "$MTK/proinfo_patched.bin" ] || die "Patched PROINFO missing."

ok "PROINFO ready."

# ----------------------------------------------------------
# WRITE PROINFO
# ----------------------------------------------------------

echo
warn "Se escribirá proinfo_patched.bin en el teléfono."
read -r -p "Escribe PATCH para continuar: " CONFIRM

[ "$CONFIRM" = PATCH ] || die "Cancelled."

wait_mtk

msg write

run_step "Writing PROINFO" \
    python3 "$MTK/mtk.py" w proinfo \
    "$MTK/proinfo_patched.bin" \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# SECCFG UNLOCK
# ----------------------------------------------------------

echo
warn "La modificación de seccfg puede provocar un factory reset."
read -r -p "Escribe UNLOCK para continuar: " CONFIRM

[ "$CONFIRM" = UNLOCK ] || die "Cancelled."

wait_mtk

msg unlock

run_step "Unlocking SECCFG" \
    python3 "$MTK/mtk.py" da seccfg unlock \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# FASTBOOT DETECTION
# ----------------------------------------------------------

echo
warn "$(msg fastboot_guide)"
if [ -t 0 ]; then
    read -r -p "Press ENTER once ready to wait for Fastboot... " _ || true
fi

FB="$(wait_fastboot_forever "$(msg fastboot)")"

ok "Fastboot: $FB"

# ----------------------------------------------------------
# FLASH COSMIC LK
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

# ----------------------------------------------------------
# WAIT FASTBOOT AGAIN
# ----------------------------------------------------------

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
printf '%s' "$GREEN"

echo "============================================"
echo "          COSMIC TEAM v$VERSION"
echo "          SUCCESS!"
echo "============================================"

printf '%s' "$RESET"

ok "$(msg done)"
ok "Backup: $BACKUP"
ok "Log: $LOG"

echo

if [ -t 0 ]; then
    read -r -p "Presiona ENTER para salir..." _
fi
