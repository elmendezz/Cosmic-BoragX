#!/usr/bin/env bash
# ==========================================================
# COSMIC TEAM v3.0.10
# Moto E22 / E22i - borag / borago
# Integrated MTKClient + PROINFO patcher
#
# Changelog:
# v3.0.0 - Base single-shot 14-partition MTKClient backup flow.
# v3.0.8 - Removed awk -u, restored single-shot mtk.py r backup.
# v3.0.9 - Full EN/ES localization and single-line MTKClient filter.
# v3.0.10 - True single-line in-place rendering for backup, write,
#           and unlock (no usb_state_monitor cursor collisions, compact
#           sector dump labels, and trailing newline only on completion).
# ==========================================================

set -u

VERSION="3.0.10"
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
COSMIC TEAM v3.0.10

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
            quiet_hint) echo "Modo silencioso en vivo (1 línea). Usa -verbose para ver todo." ;;
            verbose_hint) echo "VERBOSE ACTIVADO" ;;
            images) echo "Buscando imágenes..." ;;
            place_imgs) echo "Coloca las imágenes en:" ;;
            examples) echo "Ejemplos:" ;;
            press_enter_imgs) echo "Presiona ENTER cuando estén listas..." ;;
            apt) echo "Instalando dependencias..." ;;
            mtk) echo "Preparando mtkclient..." ;;
            da) echo "Descargando DA..." ;;
            usb) echo "Conecta el teléfono APAGADO manteniendo botones para BROM (mtkclient ya está escuchando)..." ;;
            detect) echo "Salida de mtkclient en vivo (1 línea)..." ;;
            backup) echo "Respaldando 14 particiones..." ;;
            patch) echo "Parcheando proinfo..." ;;
            warn_patch) echo "Se escribirá proinfo_patched.bin en el teléfono." ;;
            ask_patch) echo "Escribe PATCH para continuar: " ;;
            write) echo "Escribiendo proinfo..." ;;
            warn_unlock) echo "Modificar seccfg puede provocar un factory reset." ;;
            ask_unlock) echo "Escribe UNLOCK para continuar: " ;;
            unlock) echo "Desbloqueando seccfg..." ;;
            fastboot_guide) echo "Desconecta el cable USB y mantén presionados Volumen Arriba + Power hasta entrar a Fastboot (suéltalos al entrar)." ;;
            fastboot_ready) echo "Presiona ENTER cuando estés listo para esperar Fastboot... " ;;
            fastboot) echo "Esperando Fastboot (sin límite de tiempo)..." ;;
            warn_lk) echo "Comprueba que CosmicLK corresponde a borag/borago." ;;
            ask_lk) echo "Escribe FLASH para continuar: " ;;
            lk) echo "Flasheando CosmicLK..." ;;
            warn_twrp) echo "Se reemplazará boot_a por la imagen TWRP." ;;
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
            quiet_hint) echo "Live single-line quiet mode. Use -verbose for full logs." ;;
            verbose_hint) echo "VERBOSE ENABLED" ;;
            images) echo "Searching images..." ;;
            place_imgs) echo "Place the images inside:" ;;
            examples) echo "Examples:" ;;
            press_enter_imgs) echo "Press ENTER once the images are in place..." ;;
            apt) echo "Installing dependencies..." ;;
            mtk) echo "Preparing mtkclient..." ;;
            da) echo "Downloading DA..." ;;
            usb) echo "Connect the POWERED-OFF phone holding buttons for BROM (mtkclient is already listening)..." ;;
            detect) echo "Live single-line mtkclient output..." ;;
            backup) echo "Backing up 14 partitions..." ;;
            patch) echo "Patching proinfo..." ;;
            warn_patch) echo "proinfo_patched.bin will be written to the phone." ;;
            ask_patch) echo "Type PATCH to continue: " ;;
            write) echo "Writing proinfo..." ;;
            warn_unlock) echo "Modifying seccfg may trigger a factory reset." ;;
            ask_unlock) echo "Type UNLOCK to continue: " ;;
            unlock) echo "Unlocking seccfg..." ;;
            fastboot_guide) echo "Unplug the USB cable and hold Volume Up + Power until Fastboot appears (release them once in Fastboot)." ;;
            fastboot_ready) echo "Press ENTER once ready to wait for Fastboot... " ;;
            fastboot) echo "Waiting for Fastboot (no timeout)..." ;;
            warn_lk) echo "Verify CosmicLK matches borag/borago." ;;
            ask_lk) echo "Type FLASH to continue: " ;;
            lk) echo "Flashing CosmicLK..." ;;
            warn_twrp) echo "boot_a will be replaced with the TWRP image." ;;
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
    warn "$(msg no_continue)"

    if [ -t 0 ]; then
        read -r -p "$(msg press_enter_exit) " _ || true
    fi

    exit 1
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
        die "$(msg op_cancelled)"
    fi

    ok "$LABEL"
}

# Strictly single-line in-place status renderer (no cursor fights).
run_filtered_mtk() {
    RAW_FIFO="$(mktemp -u /tmp/cosmic_mtk.XXXXXX)"
    mkfifo "$RAW_FIFO"

    tee -a "$STEP_LOG" < "$RAW_FIFO" >/dev/null &
    TEE_PID=$!

    if command -v stdbuf >/dev/null 2>&1; then
        stdbuf -oL awk -v cyan="$CYAN" -v yellow="$YELLOW" -v reset="$RESET" '
            function trim(s) {
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", s)
                return s
            }
            {
                line = trim($0)
                if (line == "") next

                if (match(line, /as [^[:space:]]+\/([^\/[:space:]]+)$/, m)) {
                    status = "Dumped " m[1]
                } else if (match(line, /Dumping partition "([^"]+)"/, m)) {
                    status = "Dumping " m[1]
                } else if (line ~ /DA hash mismatch/) {
                    status = "DA hash mismatch (retrying/continuing)"
                } else if (line ~ /Error on boot to send_data/) {
                    status = "Boot send_data warning"
                } else if (line ~ /Waiting for PreLoader VCOM/) {
                    status = "Waiting for PreLoader/BROM VCOM..."
                } else if (line ~ /SOC_ID:/) {
                    status = "Handshake SOC_ID detected"
                } else if (line ~ /Handling da commands/) {
                    status = "DA stage 2 active"
                } else if (line ~ /All partitions were dumped/) {
                    status = "All partitions dumped"
                } else {
                    low = tolower(line)
                    if (low !~ /port|brom|preloader|handshake|da|status|progress|wrote|read|dumped|partitions|done|error|disconnect|usb|libusb|timeout|failed/)
                        next
                    status = line
                }

                gsub(/[[:cntrl:]]/, " ", status)
                if (length(status) > 72) status = substr(status, 1, 69) "..."
                printf "\r\033[K%s[mtk]%s %s", cyan, reset, status
                fflush()
            }
            END {
                printf "\r\033[K"
                fflush()
            }
        ' < "$RAW_FIFO"
        AWK_RC=$?
    else
        cat < "$RAW_FIFO"
        AWK_RC=$?
    fi

    "$@" >"$RAW_FIFO" 2>&1
    CMD_RC=$?

    wait "$TEE_PID" 2>/dev/null || true
    rm -f "$RAW_FIFO"

    [ "$CMD_RC" -ne 0 ] && return "$CMD_RC"
    return "$AWK_RC"
}

# Starts mtkclient first and retries automatically if handshake drops.
run_mtk_step() {
    LABEL="$1"
    shift
    ATTEMPT=1

    msg usb
    msg detect

    while true; do
        : > "$STEP_LOG"

        if [ "$VERBOSE" -eq 1 ]; then
            "$@" 2>&1 | tee -a "$STEP_LOG"
            RC=${PIPESTATUS[0]}
        else
            run_filtered_mtk "$@"
            RC=$?
        fi

        cat "$STEP_LOG" >> "$LOG"

        if [ "$RC" -eq 0 ]; then
            if grep -qiE 'preloader' "$STEP_LOG" && ! grep -qiE 'brom|handshake|da ok|protection|status|dumped|wrote|unlock' "$STEP_LOG"; then
                if [ "$LANGUAGE" = es ]; then
                    warn "Solo hubo actividad de Preloader sin confirmar handshake; reintentando..."
                else
                    warn "Only Preloader activity appeared without confirmed handshake; retrying..."
                fi
            else
                ok "$LABEL"
                return 0
            fi
        fi

        if [ "$LANGUAGE" = es ]; then
            warn "mtkclient salió ($RC) en intento #$ATTEMPT. Reescuchando ventana BROM..."
        else
            warn "mtkclient exited ($RC) on attempt #$ATTEMPT. Re-listening for next BROM window..."
        fi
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
    warn "$(msg verbose_hint)"
else
    info "$(msg quiet_hint)"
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
    warn "$(msg place_imgs)"
    echo "$COSMIC"
    echo
    echo "$(msg examples)"
    echo "  TWRP-3.7.0.img"
    echo "  CosmicLK_V1.img"
    echo
    read -r -p "$(msg press_enter_imgs) " _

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
warn "$(msg warn_patch)"
read -r -p "$(msg ask_patch)" CONFIRM

[ "$CONFIRM" = PATCH ] || die "$(msg cancelled)"

msg write

run_mtk_step "Writing PROINFO" \
    sudo env PYTHONUNBUFFERED=1 python3 "$MTK/mtk.py" w proinfo \
    "$MTK/proinfo_patched.bin" \
    --loader="$MTK/DA_BORAG.bin"

# ----------------------------------------------------------
# SECCFG UNLOCK
# ----------------------------------------------------------

echo
warn "$(msg warn_unlock)"
read -r -p "$(msg ask_unlock)" CONFIRM

[ "$CONFIRM" = UNLOCK ] || die "$(msg cancelled)"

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
    read -r -p "$(msg fastboot_ready)" _ || true
fi

FB="$(wait_fastboot_forever "$(msg fastboot)")"

ok "Fastboot: $FB"

# ----------------------------------------------------------
# FLASH LK
# ----------------------------------------------------------

echo
warn "$(msg warn_lk)"
read -r -p "$(msg ask_lk)" CONFIRM

[ "$CONFIRM" = FLASH ] || die "$(msg cancelled)"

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
warn "$(msg warn_twrp)"
read -r -p "$(msg ask_twrp)" CONFIRM

[ "$CONFIRM" = TWRP ] || die "$(msg cancelled)"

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
    read -r -p "$(msg press_enter_exit) " _
fi
