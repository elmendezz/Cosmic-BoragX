
#!/usr/bin/env bash
# ==========================================================
# COSMIC TEAM v3.0.3
# Moto E22 / E22i - borag / borago
# MTKClient | PROINFO | Fastboot | TWRP
# ==========================================================

set -uo pipefail

VERSION="3.0.3"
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

# Preserve environment language before initializing our own variable.
ENV_LANGUAGE="${LANGUAGE:-}"
ENV_LC_ALL="${LC_ALL:-}"
ENV_LC_MESSAGES="${LC_MESSAGES:-}"
ENV_LANG="${LANG:-}"

# ----------------------------------------------------------
# ARGUMENTS
# ----------------------------------------------------------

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
            echo "Cosmic Team v$VERSION"
            echo "Usage: $0 [-verbose] [-lang=es|en]"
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
# LANGUAGE DETECTION
# ----------------------------------------------------------

if [ "$LANG_OVERRIDE" -eq 0 ]; then
    LANGUAGE="en"

    LANG_SOURCES="$ENV_LANGUAGE $ENV_LC_ALL $ENV_LC_MESSAGES $ENV_LANG"

    for FILE in /etc/default/locale /etc/locale.conf; do
        if [ -r "$FILE" ]; then
            FILE_LANG="$(grep -E '^(LANGUAGE|LC_ALL|LC_MESSAGES|LANG)=' "$FILE" 2>/dev/null |
                cut -d= -f2- | tr -d '"' | tr ':' ' ' || true)"
            LANG_SOURCES="$LANG_SOURCES $FILE_LANG"
        fi
    done

    for CANDIDATE in $LANG_SOURCES; do
        CANDIDATE="$(printf '%s' "$CANDIDATE" | tr '[:upper:]' '[:lower:]')"

        case "$CANDIDATE" in
            es|es_*|es-*)
                LANGUAGE="es"
                break
                ;;
        esac
    done
fi

export COSMIC_LANG="$LANGUAGE"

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
# TRANSLATIONS
# ----------------------------------------------------------

msg() {
    KEY="$1"

    if [ "$LANGUAGE" = es ]; then
        case "$KEY" in
            banner) echo "Desbloqueo Moto E22 / E22i" ;;
            setup) echo "Preparando Cosmic..." ;;
            images) echo "Buscando imágenes..." ;;
            images_help) echo "Coloca las imágenes dentro de:" ;;
            images_wait) echo "Presiona ENTER cuando estén colocadas..." ;;
            apt) echo "Instalando dependencias..." ;;
            mtk) echo "Preparando mtkclient..." ;;
            da) echo "Descargando DA..." ;;
            usb) echo "Conecta el teléfono APAGADO en modo BROM." ;;
            detect) echo "Detectando dispositivo MediaTek..." ;;
            backup) echo "Respaldando 14 particiones..." ;;
            patch) echo "Parcheando proinfo..." ;;
            write) echo "Escribiendo proinfo..." ;;
            unlock) echo "Desbloqueando seccfg..." ;;
            fastboot) echo "Preparando entrada manual a Fastboot..." ;;
            disconnect) echo "Desconecta el cable USB." ;;
            buttons) echo "Mantén VOLUMEN ARRIBA + POWER." ;;
            hold) echo "No sueltes los botones hasta entrar en Fastboot." ;;
            reconnect) echo "Cuando aparezca Fastboot, conecta nuevamente el USB." ;;
            waiting) echo "Esperando Fastboot sin límite de tiempo..." ;;
            lk) echo "Flasheando CosmicLK..." ;;
            twrp) echo "Flasheando TWRP..." ;;
            done) echo "Proceso completado correctamente." ;;
            cancelled) echo "Operación cancelada." ;;
            backup_done) echo "Todos los respaldos fueron verificados." ;;
            patch_already) echo "PROINFO ya está parcheado." ;;
            patch_question) echo "¿Lo parcheaste antes? 😏" ;;
            patch_success) echo "PROINFO parcheado correctamente." ;;
            patch_verify) echo "Verificación PROINFO correcta." ;;
        esac
    else
        case "$KEY" in
            banner) echo "Moto E22 / E22i Bootloader Unlock" ;;
            setup) echo "Preparing Cosmic..." ;;
            images) echo "Searching images..." ;;
            images_help) echo "Place the images inside:" ;;
            images_wait) echo "Press ENTER when images are ready..." ;;
            apt) echo "Installing dependencies..." ;;
            mtk) echo "Preparing mtkclient..." ;;
            da) echo "Downloading DA..." ;;
            usb) echo "Connect the POWERED-OFF phone in BROM mode." ;;
            detect) echo "Detecting MediaTek device..." ;;
            backup) echo "Backing up 14 partitions..." ;;
            patch) echo "Patching proinfo..." ;;
            write) echo "Writing proinfo..." ;;
            unlock) echo "Unlocking seccfg..." ;;
            fastboot) echo "Preparing manual Fastboot entry..." ;;
            disconnect) echo "Disconnect the USB cable." ;;
            buttons) echo "Hold VOLUME UP + POWER." ;;
            hold) echo "Do not release until Fastboot mode appears." ;;
            reconnect) echo "Reconnect USB once Fastboot appears." ;;
            waiting) echo "Waiting for Fastboot indefinitely..." ;;
            lk) echo "Flashing CosmicLK..." ;;
            twrp) echo "Flashing TWRP..." ;;
            done) echo "Process completed successfully." ;;
            cancelled) echo "Operation cancelled." ;;
            backup_done) echo "All backups verified." ;;
            patch_already) echo "PROINFO is already patched." ;;
            patch_question) echo "Did you patch it already? 😏" ;;
            patch_success) echo "PROINFO patched successfully." ;;
            patch_verify) echo "PROINFO verification successful." ;;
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
# TERMINAL LAUNCHER
# ----------------------------------------------------------

SELF="$(readlink -f "$0" 2>/dev/null || realpath "$0" 2>/dev/null || printf '%s' "$0")"

launch_terminal() {
    [ "${COSMIC_IN_NEW_TERM:-0}" = 1 ] && return 1
    [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || return 1

    if command -v gnome-terminal >/dev/null 2>&1; then
        gnome-terminal --title="Cosmic Team v$VERSION" -- \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec "$@"' \
            cosmic bash "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v xfce4-terminal >/dev/null 2>&1; then
        CMD="export COSMIC_IN_NEW_TERM=1; exec bash $(printf '%q' "$SELF")"
        for ARG in "$@"; do
            CMD="$CMD $(printf '%q' "$ARG")"
        done
        xfce4-terminal --hold --command="bash -c $(printf '%q' "$CMD")" \
            >/dev/null 2>&1 &
        return 0

    elif command -v mate-terminal >/dev/null 2>&1; then
        mate-terminal --title="Cosmic Team" -- \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec "$@"' \
            cosmic bash "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v konsole >/dev/null 2>&1; then
        konsole --separate -e \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec "$@"' \
            cosmic bash "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v xterm >/dev/null 2>&1; then
        xterm -T "Cosmic Team" -e \
            bash -c 'export COSMIC_IN_NEW_TERM=1; exec "$@"' \
            cosmic bash "$SELF" "$@" >/dev/null 2>&1 &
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
# DIRECTORIES AND LOGS
# ----------------------------------------------------------

mkdir -p "$COSMIC" "$BACKUP" "$MTK" || exit 1
touch "$LOG" "$STEP_LOG"

exec 3>&1 4>&2

# ----------------------------------------------------------
# ERROR HANDLING
# ----------------------------------------------------------

die() {
    fail "$*"
    echo
    warn "Log: $LOG"

    if [ "$LANGUAGE" = es ]; then
        warn "No se continuarán las siguientes operaciones."
        read -r -p "Presiona ENTER para salir..." _ || true
    else
        warn "No further operations will be performed."
        read -r -p "Press ENTER to exit..." _ || true
    fi

    exit 1
}

confirm() {
    PROMPT="$1"
    EXPECTED="$2"

    echo
    warn "$PROMPT"

    if [ "$LANGUAGE" = es ]; then
        read -r -p "Escribe $EXPECTED para continuar: " ANSWER
    else
        read -r -p "Type $EXPECTED to continue: " ANSWER
    fi

    [ "$ANSWER" = "$EXPECTED" ] || die "$(msg cancelled)"
}

# ----------------------------------------------------------
# COMMAND EXECUTOR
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
        tail -n 35 "$STEP_LOG"
        die "Operation failed."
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

    [ "$DONE" -eq "$TOTAL" ] && printf '\n'
}

# ----------------------------------------------------------
# MTKCLIENT PARTITION READER
# ----------------------------------------------------------

backup_partition() {
    PART="$1"
    DEST="$BACKUP/$PART.bin"

    info "Reading $PART..."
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

    if [ "$RC" -ne 0 ]; then
        fail "Failed reading $PART (exit $RC)"
        tail -n 35 "$STEP_LOG"
        die "Backup interrupted."
    fi

    if [ ! -s "$DEST" ]; then
        die "Empty or missing backup: $PART.bin"
    fi

    ok "$PART saved."
}

# ----------------------------------------------------------
# BROM DETECTION
# ----------------------------------------------------------

detect_mtk() {
    lsusb 2>/dev/null | grep -i 'ID 0e8d:' || true
}

wait_mtk() {
    msg usb
    msg detect

    N=0

    while [ "$N" -lt 90 ]; do
        FOUND="$(detect_mtk)"

        if [ -n "$FOUND" ]; then
            echo
            ok "MediaTek detected:"
            echo "$FOUND"
            return 0
        fi

        printf '\rWaiting for BROM: %02ds' "$N"
        sleep 1
        N=$((N + 1))
    done

    echo
    die "MediaTek device not detected. Check USB/BROM."
}

# ----------------------------------------------------------
# FASTBOOT DETECTION - NO TIMEOUT
# ----------------------------------------------------------

JOKES_EN=(
    "You are in a bootloop now!"
    "Great! You bricked your Motoputa E22!"
    "Motorola engineers are watching you."
    "Fastboot is your new home."
    "Don't panic. Probably."
    "Have you tried turning it off and on again?"
    "Your phone is having an existential crisis."
    "Cosmic Team says: good luck, astronaut!"
    "This is fine. Everything is fine."
    "Welcome to the Fastboot dimension."
)

JOKES_ES=(
    "¡Ahora vives en un bootloop!"
    "¡Genial! Brickeaste tu Motoputa E22."
    "Los ingenieros de Motorola te están observando."
    "Fastboot es tu nuevo hogar."
    "No entres en pánico. Probablemente."
    "¿Ya intentaste apagarlo y encenderlo?"
    "Tu teléfono está teniendo una crisis existencial."
    "Cosmic Team dice: ¡buena suerte, astronauta!"
    "Todo está bien. Absolutamente todo."
    "Bienvenido a la dimensión Fastboot."
)

random_joke() {
    RANDOM_NUMBER="$(od -An -N2 -tu2 /dev/urandom | tr -d ' ')"
    RANDOM_NUMBER="${RANDOM_NUMBER:-0}"

    if [ "$LANGUAGE" = es ]; then
        INDEX=$((RANDOM_NUMBER % ${#JOKES_ES[@]}))
        warn "${JOKES_ES[$INDEX]}"
    else
        INDEX=$((RANDOM_NUMBER % ${#JOKES_EN[@]}))
        warn "${JOKES_EN[$INDEX]}"
    fi
}

wait_fastboot_forever() {
    ATTEMPTS=0

    msg waiting

    while true; do
        FB="$(fastboot devices 2>/dev/null | awk 'NR==1 {print $1}')"

        if [ -n "$FB" ]; then
            echo
            ok "Fastboot detected: $FB"
            return 0
        fi

        ATTEMPTS=$((ATTEMPTS + 1))

        printf '\rWaiting for Fastboot... [%s]' "$ATTEMPTS"

        if [ $((ATTEMPTS % 8)) -eq 0 ]; then
            echo
            random_joke
        fi

        sleep 2
    done
}

# ----------------------------------------------------------
# HEADER
# ----------------------------------------------------------

echo
printf '%s' "$CYAN"
echo "=================================================="
echo "              COSMIC TEAM v$VERSION"
echo "              $(msg banner)"
echo "=================================================="
printf '%s' "$RESET"

msg setup
ok "$COSMIC"

info "Language: $LANGUAGE"

if [ "$VERBOSE" -eq 1 ]; then
    warn "VERBOSE MODE ENABLED"
else
    info "Quiet mode enabled."
fi

# ----------------------------------------------------------
# IMAGE DETECTION
# ----------------------------------------------------------

msg images

find_twrp() {
    find "$COSMIC" -maxdepth 1 -type f \
        -iname '*twrp*.img' -print | sort
}

find_lk() {
    find "$COSMIC" -maxdepth 1 -type f \
        -iname '*cosmiclk*.img' -print | sort
}

select_image() {
    NAME="$1"
    RESULT="$2"

    COUNT="$(printf '%s\n' "$RESULT" | awk 'NF {n++} END {print n+0}')"

    [ "$COUNT" -gt 0 ] || die "No $NAME image found in $COSMIC"

    [ "$COUNT" -eq 1 ] || {
        echo "$RESULT"
        die "Multiple $NAME images found. Keep only one."
    }

    printf '%s\n' "$RESULT"
}

TWRP_FOUND="$(find_twrp)"
LK_FOUND="$(find_lk)"

if [ -z "$TWRP_FOUND" ] || [ -z "$LK_FOUND" ]; then
    echo
    msg images_help
    echo "$COSMIC"
    echo
    echo "Examples:"
    echo "  TWRP-3.7.0.img"
    echo "  CosmicLK_V1.img"
    echo

    msg images_wait
    read -r _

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
# APT DEPENDENCIES
# ----------------------------------------------------------

msg apt

export DEBIAN_FRONTEND=noninteractive

run_step "APT update" sudo apt-get update -qq

run_step "APT dependencies" sudo apt-get install -y -qq \
    git \
    python3 \
    python3-pip \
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
# DOWNLOAD DA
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
# BACKUP EXACTLY 14 PARTITIONS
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
ok "$(msg backup_done)"
ok "Backup directory: $BACKUP"

# ----------------------------------------------------------
# INTEGRATED PROINFO PATCHER
# ----------------------------------------------------------

msg patch

python3 - "$BACKUP/proinfo.bin" "$MTK/proinfo_patched.bin" <<'PY'
from pathlib import Path
import shutil
import sys
import os

ES = os.environ.get("COSMIC_LANG", "en") == "es"

def say(en, es):
    print(es if ES else en)

source = Path(sys.argv[1])
target = Path(sys.argv[2])

if not source.is_file():
    raise SystemExit(
        "No se encontró proinfo.bin" if ES
        else "proinfo.bin not found"
    )

if source.stat().st_size <= 0xCD9:
    raise SystemExit(
        "Tamaño de PROINFO inválido" if ES
        else "Invalid PROINFO size"
    )

# Preserve original backup.
shutil.copy2(source, target)

with target.open("r+b") as f:
    f.seek(0xCD9)
    original = f.read(1)

    print(f"Original byte: 0x{original.hex()}")

    if original == b"\x62":
        print()
        say(
            "Did you patch it already? 😏",
            "¿Lo parcheaste antes? 😏"
        )
        say(
            "PROINFO is already patched. No changes needed.",
            "PROINFO ya está parcheado. No necesita modificaciones."
        )

    elif original == b"\x61":
        f.seek(0xCD9)
        f.write(b"\x62")
        f.flush()
        os.fsync(f.fileno())

        say(
            "PROINFO patched successfully.",
            "PROINFO parcheado correctamente."
        )

    else:
        raise SystemExit(
            f"Unexpected byte 0x{original.hex()} at 0xCD9. "
            "Expected 0x61 or 0x62."
        )

with target.open("rb") as f:
    f.seek(0xCD9)
    result = f.read(1)

if result != b"\x62":
    raise SystemExit("PROINFO verification failed.")

say(
    "PROINFO verification: OK",
    "Verificación PROINFO correcta."
)
PY

RC=$?

[ "$RC" -eq 0 ] || die "PROINFO patch failed."
[ -s "$MTK/proinfo_patched.bin" ] || die "Patched PROINFO missing."

ok "PROINFO ready."

# ----------------------------------------------------------
# WRITE PROINFO
# ----------------------------------------------------------

if [ "$LANGUAGE" = es ]; then
    confirm "Se escribirá proinfo_patched.bin en el teléfono." PATCH
else
    confirm "proinfo_patched.bin will be written to the phone." PATCH
fi

wait_mtk

msg write

run_step "Writing PROINFO" \
    python3 "$MTK/mtk.py" w proinfo \
    "$MTK/proinfo_patched.bin" \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# SECCFG UNLOCK
# ----------------------------------------------------------

if [ "$LANGUAGE" = es ]; then
    confirm "Se modificará seccfg. Esta operación puede provocar un factory reset." UNLOCK
else
    confirm "seccfg will be modified. This operation may trigger a factory reset." UNLOCK
fi

wait_mtk

msg unlock

run_step "Unlocking SECCFG" \
    python3 "$MTK/mtk.py" da seccfg unlock \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# MANUAL FASTBOOT ENTRY
# ----------------------------------------------------------

echo
msg fastboot
echo

warn "$(msg disconnect)"
echo

msg buttons
msg hold
msg reconnect

echo

if [ "$LANGUAGE" = es ]; then
    read -r -p "Presiona ENTER cuando estés listo..." _
else
    read -r -p "Press ENTER when ready..." _
fi

wait_fastboot_forever

# ----------------------------------------------------------
# FLASH COSMIC LK
# ----------------------------------------------------------

echo

if [ "$LANGUAGE" = es ]; then
    confirm "Comprueba que CosmicLK corresponde a borag/borago." FLASH
else
    confirm "Verify that CosmicLK matches your borag/borago device." FLASH
fi

msg lk

run_step "Flashing CosmicLK" \
    fastboot flash lk_a "$LK_IMG"

# ----------------------------------------------------------
# REBOOT TO BOOTLOADER
# ----------------------------------------------------------

run_step "Rebooting bootloader" fastboot reboot bootloader

# Wait indefinitely for Fastboot again.
wait_fastboot_forever

# ----------------------------------------------------------
# FLASH TWRP
# ----------------------------------------------------------

if [ "$LANGUAGE" = es ]; then
    confirm "Se reemplazará boot_a por la imagen TWRP." TWRP
else
    confirm "boot_a will be replaced with the TWRP image." TWRP
fi

msg twrp

run_step "Flashing TWRP" \
    fastboot flash boot_a "$TWRP_IMG"

# ----------------------------------------------------------
# SUCCESS
# ----------------------------------------------------------

echo
printf '%s' "$GREEN"

echo "=================================================="
echo "              COSMIC TEAM v$VERSION"
echo "                    SUCCESS"
echo "=================================================="

printf '%s' "$RESET"

ok "$(msg done)"
ok "Backup: $BACKUP"
ok "Log: $LOG"

echo

if [ "$LANGUAGE" = es ]; then
    read -r -p "Presiona ENTER para salir..." _
else
    read -r -p "Press ENTER to exit..." _
fi
