
#!/bin/sh
# ==========================================================
# Cosmic Team | Moto E22 / E22i | borag / borago
# Bootloader Unlock - v1.5.0
# ==========================================================

set -u

VERSION="1.5.0"
REPO="https://github.com/bkerler/mtkclient.git"
DA_URL="https://github.com/elmendezz/Cosmic-BoragX/releases/download/da-v1/DA_BORAG.bin"

COSMIC="${COSMIC_WORK_DIR:-$HOME/Cosmic}"
BACKUP="$COSMIC/backup"
MTK="$COSMIC/mtkclient"
LOG="$COSMIC/unlock-bootloader.log"

VERBOSE=0
LANGUAGE="${LANG:-en}"
case "$LANGUAGE" in es*|ES*) LANGUAGE=es ;; *) LANGUAGE=en ;; esac

GREEN=''
RED=''
YELLOW=''
CYAN=''
RESET=''

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    GREEN="$(printf '\033[32m')"
    RED="$(printf '\033[31m')"
    YELLOW="$(printf '\033[33m')"
    CYAN="$(printf '\033[36m')"
    RESET="$(printf '\033[0m')"
fi

ok()   { printf '%s[OK]%s %s\n' "$GREEN" "$RESET" "$*"; }
info() { printf '%s[*]%s %s\n' "$CYAN" "$RESET" "$*"; }
warn() { printf '%s[!]%s %s\n' "$YELLOW" "$RESET" "$*"; }
fail() { printf '%s[ERROR]%s %s\n' "$RED" "$RESET" "$*" >&2; }

tr() {
    if [ "$LANGUAGE" = es ]; then
        case "$1" in
            banner) echo "Cosmic Team | Desbloqueo Moto E22 / E22i" ;;
            setup) echo "Preparando entorno Cosmic..." ;;
            apt) echo "Instalando dependencias..." ;;
            mtk) echo "Preparando mtkclient..." ;;
            da) echo "Descargando DA_BORAG.bin..." ;;
            images) echo "Buscando imágenes de Cosmic..." ;;
            usb) echo "Conecta el teléfono APAGADO en modo BROM." ;;
            detect) echo "Esperando dispositivo MediaTek..." ;;
            backup) echo "Respaldando particiones seleccionadas..." ;;
            patch) echo "Aplicando parche a proinfo..." ;;
            flashpro) echo "Escribiendo proinfo parcheado..." ;;
            unlock) echo "Desbloqueando seccfg..." ;;
            fastboot) echo "Esperando dispositivo Fastboot..." ;;
            lk) echo "Flasheando CosmicLK..." ;;
            twrp) echo "Flasheando TWRP..." ;;
            done) echo "Proceso completado." ;;
            *) echo "$1" ;;
        esac
    else
        case "$1" in
            banner) echo "Cosmic Team | Moto E22 / E22i Bootloader Unlock" ;;
            setup) echo "Preparing Cosmic environment..." ;;
            apt) echo "Installing dependencies..." ;;
            mtk) echo "Preparing mtkclient..." ;;
            da) echo "Downloading DA_BORAG.bin..." ;;
            images) echo "Searching Cosmic images..." ;;
            usb) echo "Connect the POWERED-OFF phone in BROM mode." ;;
            detect) echo "Waiting for MediaTek device..." ;;
            backup) echo "Backing up selected partitions..." ;;
            patch) echo "Patching proinfo..." ;;
            flashpro) echo "Writing patched proinfo..." ;;
            unlock) echo "Unlocking seccfg..." ;;
            fastboot) echo "Waiting for Fastboot device..." ;;
            lk) echo "Flashing CosmicLK..." ;;
            twrp) echo "Flashing TWRP..." ;;
            done) echo "Process completed." ;;
            *) echo "$1" ;;
        esac
    fi
}

usage() {
    cat <<'EOF'
Cosmic Team v1.5.0

Usage:
  sh unlock-bootloader.sh [-verbose] [-lang=es|en]

Options:
  -verbose     Show complete live command output.
  -lang=es     Spanish interface.
  -lang=en     English interface.
  -h           Show help.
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
            fail "Unknown option: $1"
            usage
            exit 2
            ;;
    esac
    shift
done

# ----------------------------------------------------------
# New terminal launcher
# ----------------------------------------------------------

SELF="$(readlink -f "$0" 2>/dev/null || printf '%s' "$0")"

launch_terminal() {
    [ "${COSMIC_IN_NEW_TERM:-0}" = 1 ] && return 1
    [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || return 1

    if command -v x-terminal-emulator >/dev/null 2>&1; then
        x-terminal-emulator -e sh -c \
            'export COSMIC_IN_NEW_TERM=1; exec sh "$@"' \
            sh "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v gnome-terminal >/dev/null 2>&1; then
        gnome-terminal --title="Cosmic Team" -- \
            sh -c 'export COSMIC_IN_NEW_TERM=1; exec sh "$@"' \
            sh "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v xfce4-terminal >/dev/null 2>&1; then
        xfce4-terminal --hold -e \
            "sh -c 'export COSMIC_IN_NEW_TERM=1; exec sh \"\$@\"' sh \"$SELF\" $(printf '%s' "$*")" \
            >/dev/null 2>&1 &
        return 0

    elif command -v konsole >/dev/null 2>&1; then
        konsole --separate -e sh -c \
            'export COSMIC_IN_NEW_TERM=1; exec sh "$@"' \
            sh "$SELF" "$@" >/dev/null 2>&1 &
        return 0

    elif command -v xterm >/dev/null 2>&1; then
        xterm -T "Cosmic Team" -e sh -c \
            'export COSMIC_IN_NEW_TERM=1; exec sh "$@"' \
            sh "$SELF" "$@" >/dev/null 2>&1 &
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
# Error handling
# ----------------------------------------------------------

STEP_LOG="$COSMIC/step.log"
mkdir -p "$COSMIC" 2>/dev/null || true

cleanup() {
    if [ -n "${TAIL_PID:-}" ]; then
        kill "$TAIL_PID" 2>/dev/null || true
    fi
}
trap cleanup EXIT INT TERM

die() {
    fail "$*"
    echo
    warn "Log: $LOG"
    warn "No se continuará con las siguientes operaciones."
    echo
    if [ -t 0 ]; then
        printf 'Presiona ENTER para salir...'
        read -r _ || true
    fi
    exit 1
}

# ----------------------------------------------------------
# Live execution with quiet mode / verbose mode
# ----------------------------------------------------------

run_step() {
    LABEL="$1"
    shift

    info "$LABEL"

    : > "$STEP_LOG"

    "$@" >"$STEP_LOG" 2>&1 &
    CMD_PID=$!

    TAIL_PID=""

    if [ "$VERBOSE" -eq 1 ]; then
        tail -n 0 -f "$STEP_LOG" &
        TAIL_PID=$!
    else
        SPINNER='|/-\'
        I=0

        while kill -0 "$CMD_PID" 2>/dev/null; do
            CHAR=$(printf '%s' "$SPINNER" | cut -c $((I % 4 + 1)))
            printf '\r%s[%s]%s ' "$CYAN" "$CHAR" "$RESET"
            sleep 0.15
            I=$((I + 1))
        done
    fi

    if wait "$CMD_PID"; then
        RC=0
    else
        RC=$?
    fi

    if [ -n "$TAIL_PID" ]; then
        kill "$TAIL_PID" 2>/dev/null || true
        wait "$TAIL_PID" 2>/dev/null || true
        TAIL_PID=""
    fi

    cat "$STEP_LOG" >> "$LOG"

    if [ "$RC" -ne 0 ]; then
        printf '\n'
        fail "$LABEL (exit code $RC)"
        echo "---- Últimas líneas del error ----"
        tail -n 35 "$STEP_LOG"
        die "Operación interrumpida."
    fi

    if [ "$VERBOSE" -eq 0 ]; then
        printf '\r\033[K'
    fi

    ok "$LABEL"
}

# ----------------------------------------------------------
# Environment
# ----------------------------------------------------------

msg="$(tr banner)"
printf '%s\n' "$msg"
printf '%s\n' "Version: $VERSION"
echo

tr setup
mkdir -p "$COSMIC" "$BACKUP" "$MTK" || die "Cannot create directories."

touch "$LOG"

# ----------------------------------------------------------
# Locate images BEFORE any device modifications
# ----------------------------------------------------------

tr images

find_images() {
    find "$COSMIC" -maxdepth 1 -type f -iname '*twrp*.img' -print
}

find_lk() {
    find "$COSMIC" -maxdepth 1 -type f -iname '*cosmiclk*.img' -print
}

select_image() {
    KIND="$1"
    FOUND="$2"
    COUNT=$(printf '%s\n' "$FOUND" | awk 'NF {n++} END {print n+0}')

    if [ "$COUNT" -eq 0 ]; then
        die "No se encontró $KIND en $COSMIC"
    fi

    if [ "$COUNT" -gt 1 ]; then
        fail "Hay varias imágenes $KIND:"
        printf '%s\n' "$FOUND"
        die "Deja solamente una imagen válida."
    fi

    printf '%s\n' "$FOUND"
}

TWRP_FOUND="$(find_images)"
LK_FOUND="$(find_lk)"

if [ -z "$TWRP_FOUND" ] || [ -z "$LK_FOUND" ]; then
    echo
    warn "Coloca las imágenes dentro de:"
    echo "  $COSMIC"
    echo
    echo "Ejemplos:"
    echo "  CosmicLK.img"
    echo "  twrp-cosmicteam.img"
    echo
    printf 'Presiona ENTER cuando estén colocadas...'
    read -r _ </dev/tty || die "No hay terminal interactiva."

    TWRP_FOUND="$(find_images)"
    LK_FOUND="$(find_lk)"
fi

TWRP_IMG="$(select_image TWRP "$TWRP_FOUND")"
LK_IMG="$(select_image CosmicLK "$LK_FOUND")"

[ -s "$TWRP_IMG" ] || die "TWRP está vacío."
[ -s "$LK_IMG" ] || die "CosmicLK está vacío."

ok "TWRP: $(basename "$TWRP_IMG")"
ok "LK: $(basename "$LK_IMG")"

# ----------------------------------------------------------
# APT dependencies (quiet)
# ----------------------------------------------------------

tr apt

export DEBIAN_FRONTEND=noninteractive

run_step "APT update" sudo apt-get update -qq

run_step "APT dependencies" sudo apt-get install -y -qq \
    git python3 python3-usb python3-serial \
    python3-pycryptodome python3-colorama \
    python3-requests python3-elftools \
    curl android-tools-fastboot udev usbutils

# ----------------------------------------------------------
# mtkclient
# ----------------------------------------------------------

tr mtk

if [ -d "$MTK/.git" ]; then
    run_step "Updating mtkclient" \
        git -C "$MTK" pull --ff-only -q
else
    rm -rf "$MTK"
    run_step "Cloning mtkclient" \
        git clone --depth=1 -q "$REPO" "$MTK"
fi

# ----------------------------------------------------------
# Download DA
# ----------------------------------------------------------

tr da

if [ ! -s "$MTK/DA_BORAG.bin" ]; then
    run_step "Downloading DA_BORAG.bin" \
        curl -fLsS --retry 2 --connect-timeout 15 \
        --max-time 240 "$DA_URL" -o "$MTK/DA_BORAG.bin"
fi

[ -s "$MTK/DA_BORAG.bin" ] || die "DA_BORAG.bin is missing."

# ----------------------------------------------------------
# USB rules
# ----------------------------------------------------------

sudo tee /etc/udev/rules.d/51-cosmic-mtk.rules >/dev/null <<'EOF'
SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="22b8", MODE="0666", GROUP="plugdev"
EOF

sudo chmod 644 /etc/udev/rules.d/51-cosmic-mtk.rules
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=usb

ok "USB permissions configured."

# ----------------------------------------------------------
# BROM detection
# ----------------------------------------------------------

detect_mtk() {
    if command -v lsusb >/dev/null 2>&1; then
        lsusb | grep -i 'ID 0e8d:' || true
        return
    fi

    for D in /sys/bus/usb/devices/*; do
        [ -r "$D/idVendor" ] || continue
        [ "$(cat "$D/idVendor")" = "0e8d" ] || continue
        printf '0e8d:%s\n' "$(cat "$D/idProduct")"
    done
}

wait_mtk() {
    tr usb
    tr detect

    N=0
    while [ "$N" -lt 90 ]; do
        FOUND="$(detect_mtk)"
        if [ -n "$FOUND" ]; then
            ok "MediaTek USB detected:"
            printf '%s\n' "$FOUND"
            return 0
        fi

        printf '\rWaiting for BROM... %02ds' "$N"
        sleep 1
        N=$((N + 1))
    done

    echo
    die "MediaTek BROM not detected. Check USB cable and power state."
}

# ----------------------------------------------------------
# Exact backup list
# ----------------------------------------------------------

tr backup

PARTITIONS="boot_a,boot_b,vbmeta_a,vbmeta_b,vbmeta_system_a,vbmeta_system_b,vbmeta_vendor_a,vbmeta_vendor_b,nvdata,nvcfg,seccfg,proinfo,nvram,logo"

FILES="$BACKUP/boot_a.bin,$BACKUP/boot_b.bin,$BACKUP/vbmeta_a.bin,$BACKUP/vbmeta_b.bin,$BACKUP/vbmeta_system_a.bin,$BACKUP/vbmeta_system_b.bin,$BACKUP/vbmeta_vendor_a.bin,$BACKUP/vbmeta_vendor_b.bin,$BACKUP/nvdata.bin,$BACKUP/nvcfg.bin,$BACKUP/seccfg.bin,$BACKUP/proinfo.bin,$BACKUP/nvram.bin,$BACKUP/logo.bin"

wait_mtk

run_step "Reading selected partitions" \
    sh -c 'cd "$1" && python3 mtk.py r "$2" "$3" --loader="$4"' \
    sh "$MTK" "$PARTITIONS" "$FILES" "$MTK/DA_BORAG.bin"

# Validate ALL requested backup files.
for NAME in \
    boot_a boot_b \
    vbmeta_a vbmeta_b \
    vbmeta_system_a vbmeta_system_b \
    vbmeta_vendor_a vbmeta_vendor_b \
    nvdata nvcfg seccfg proinfo nvram logo
do
    [ -s "$BACKUP/$NAME.bin" ] || die "Missing or empty backup: $NAME.bin"
done

ok "All 14 partition backups verified."
echo "Backup directory: $BACKUP"

# ----------------------------------------------------------
# Integrated PROINFO patcher
# ----------------------------------------------------------

tr patch

python3 - "$BACKUP/proinfo.bin" "$MTK/proinfo_patched.bin" <<'PY'
from pathlib import Path
import shutil
import sys

src = Path(sys.argv[1])
dst = Path(sys.argv[2])

if not src.is_file():
    raise SystemExit("proinfo.bin backup does not exist")

if src.stat().st_size <= 0xCD9:
    raise SystemExit("proinfo.bin is too small")

# Never modify the original backup.
shutil.copy2(src, dst)

with dst.open("r+b") as f:
    f.seek(0xCD9)
    original = f.read(1)

    print(f"Original byte: {original.hex() if original else 'EMPTY'}")

    if original != b"\x61":
        raise SystemExit(
            f"Unexpected byte at 0xCD9: {original.hex()}. "
            "Expected 61. No flash operation performed."
        )

    f.seek(0xCD9)
    f.write(b"\x62")
    f.flush()

with dst.open("rb") as f:
    f.seek(0xCD9)
    if f.read(1) != b"\x62":
        raise SystemExit("Patch verification failed")

print("PROINFO patch verified successfully.")
PY

RC=$?
[ "$RC" -eq 0 ] || die "PROINFO patch failed."

[ -s "$MTK/proinfo_patched.bin" ] || die "Patched file missing."

ok "Original backup preserved."
ok "proinfo_patched.bin generated."

# ----------------------------------------------------------
# Write PROINFO
# ----------------------------------------------------------

echo
warn "The next operation writes the modified PROINFO partition."
printf 'Type PATCH to continue: '
read -r CONFIRM </dev/tty || die "No interactive terminal."

[ "$CONFIRM" = PATCH ] || die "Operation cancelled."

tr flashpro

wait_mtk

run_step "Writing PROINFO" \
    sh -c 'cd "$1" && python3 mtk.py w proinfo "$2" --loader="$3"' \
    sh "$MTK" "$MTK/proinfo_patched.bin" "$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# Unlock SECCFG
# ----------------------------------------------------------

echo
warn "SECCFG modification can trigger a factory reset."
printf 'Type UNLOCK to continue: '
read -r CONFIRM </dev/tty || die "No interactive terminal."

[ "$CONFIRM" = UNLOCK ] || die "Operation cancelled."

tr unlock

wait_mtk

run_step "SECCFG unlock" \
    sh -c 'cd "$1" && python3 mtk.py da seccfg unlock --loader="$2"' \
    sh "$MTK" "$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# Fastboot detection
# ----------------------------------------------------------

tr fastboot

N=0
FB=""

while [ "$N" -lt 90 ]; do
    FB="$(fastboot devices 2>/dev/null | awk 'NR==1 {print $1}')"
    [ -n "$FB" ] && break
    printf '\rWaiting for Fastboot... %02ds' "$N"
    sleep 1
    N=$((N + 1))
done

echo
[ -n "$FB" ] || die "Fastboot device not detected."

ok "Fastboot: $FB"

# ----------------------------------------------------------
# Flash CosmicLK
# ----------------------------------------------------------

echo
warn "Flashing LK can make the device unbootable if the image is incorrect."
printf 'Type FLASH to continue: '
read -r CONFIRM </dev/tty || die "No interactive terminal."

[ "$CONFIRM" = FLASH ] || die "Operation cancelled."

tr lk

run_step "Flashing CosmicLK.img" \
    fastboot flash lk_a "$LK_IMG"

run_step "Rebooting bootloader" fastboot reboot bootloader

# Wait for fastboot again.
N=0
FB=""

while [ "$N" -lt 60 ]; do
    FB="$(fastboot devices 2>/dev/null | awk 'NR==1 {print $1}')"
    [ -n "$FB" ] && break
    sleep 1
    N=$((N + 1))
done

[ -n "$FB" ] || die "Fastboot did not return after reboot."

# ----------------------------------------------------------
# Flash TWRP
# ----------------------------------------------------------

echo
warn "Flashing TWRP to boot_a replaces the current boot_a image."
printf 'Type TWRP to continue: '
read -r CONFIRM </dev/tty || die "No interactive terminal."

[ "$CONFIRM" = TWRP ] || die "Operation cancelled."

tr twrp

run_step "Flashing TWRP image" \
    fastboot flash boot_a "$TWRP_IMG"

# ----------------------------------------------------------
# Finished
# ----------------------------------------------------------

echo
printf '%s\n' "$GREEN"
echo "  ========================================="
echo "       COSMIC TEAM - SUCCESS"
echo "  ========================================="
printf '%s\n' "$RESET"

ok "$(tr done)"
ok "Backups: $BACKUP"
ok "Logs: $LOG"

echo
if [ -t 0 ]; then
    printf 'Press ENTER to exit...'
    read -r _ || true
fi
