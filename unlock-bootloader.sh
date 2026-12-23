#!/bin/sh

set -eu

SCRIPT_VERSION="1.3.0"
SCRIPT_URL="https://raw.githubusercontent.com/elmendezz/Cosmic-BoragX/refs/heads/main/unlock-bootloader.sh"
WORK_DIR="${COSMIC_WORK_DIR:-$HOME/Cosmic}"
MTK_DIR="${WORK_DIR}/mtkclient"
BACKUP_DIR="${WORK_DIR}/backup"
DA_URL="https://github.com/elmendezz/Cosmic-BoragX/releases/download/da-v1/DA_BORAG.bin"
PATCHER_URL="https://raw.githubusercontent.com/elmendezz/Cosmic-BoragX/main/patch-proinfo.py"
MTKCLIENT_REPO="https://github.com/bkerler/mtkclient.git"

RAW_LANG="${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}"
case "$RAW_LANG" in
    es*|ES*) UI_LANG="es" ;;
    *)       UI_LANG="en" ;;
esac

msg() {
    key="$1"
    shift || true
    if [ "$UI_LANG" = "es" ]; then
        case "$key" in
            banner)          printf '%s\n' "=== Cosmic Team | Desbloqueo Bootloader Moto E22 / E22i (borag / borago) [v%s] ===" "$1" ;;
            ver_check)       printf '%s\n' "[*] Versión local: v%s | Comprobando GitHub..." "$1" ;;
            ver_update)      printf '%s\n' "[!] Nueva versión detectada en GitHub (hash %s). Descargando..." "$1" ;;
            ver_same)        printf '%s\n' "[OK] Estás en la última versión de GitHub." ;;
            ver_skip)        printf '%s\n' "[!] No se pudo comprobar la versión remota; continuando." ;;
            warn_reset)      printf '%s\n' "[AVISO] Desbloquear el bootloader hará factory reset y borrará tus datos." ;;
            deps_start)      printf '%s\n' "[*] Instalando dependencias de apt..." ;;
            async_dl)        printf '%s\n' "[*] Descargando mtkclient, DA_BORAG.bin y patch-proinfo.py de forma asíncrona..." ;;
            dl_wait)         printf '%s\n' "[*] Esperando a que terminen las descargas en segundo plano..." ;;
            dl_fail)         printf '%s\n' "[ERROR] Falló una o más descargas asíncronas (mtk=%s, da=%s, patch=%s)." "$1" "$2" "$3" ;;
            udev_setup)      printf '%s\n' "[*] Copiando y recargando reglas udev USB..." ;;
            plug_brom_now)   printf '%s\n' "[!] Conecta el teléfono APAGADO AHORA (sin botones, BROM activo)..." ;;
            step_backup)     printf '%s\n' "[1/4] Respaldando particiones críticas (proinfo, boot_a/b, vbmeta, seccfg, preloader)..." ;;
            mtk_fail)        printf '%s\n' "[ERROR] mtk.py falló (código %s). Revisa conexión USB / BROM." "$1" ;;
            patch_pause)     printf '%s\n' "[!] Verifica que el backup terminó y presiona ENTER para continuar el parcheo..." ;;
            missing_backup)  printf '%s\n' "[ERROR] No se encontró proinfo.bin en %s. Conecta el teléfono y repite el backup." "$1" ;;
            step_patch)      printf '%s\n' "[2/4] Ejecutando patch-proinfo.py..." ;;
            step_flash_pro)  printf '%s\n' "[3/4] Flasheando proinfo_patched.bin..." ;;
            step_unlock_sec) printf '%s\n' "[4/4] Desbloqueando seccfg..." ;;
            missing_pro)     printf '%s\n' "[ERROR] No se encontró proinfo_patched.bin tras ejecutar patch-proinfo.py." ;;
            fastboot_check)  printf '%s\n' "[!] ¿Ya colocaste CosmicLK.img y twrp-cosmicteam.img en %s?" "$1" ;;
            fastboot_hint)   printf '%s\n' "    Pon el teléfono en Fastboot conectado por USB y presiona ENTER para continuar..." ;;
            missing_img)     printf '%s\n' "[ERROR] Aún no colocaste %s en %s." "$1" "$2" ;;
            flash_lk)        printf '%s\n' "[Fastboot 1/2] Flasheando CosmicLK.img en lk_a..." ;;
            reboot_bl)       printf '%s\n' "[Fastboot] Reiniciando a bootloader..." ;;
            flash_twrp)      printf '%s\n' "[Fastboot 2/2] Flasheando twrp-cosmicteam.img en boot_a..." ;;
            done)            printf '%s\n' "[OK] Proceso completado. IMEI preservado y sin relock silencioso." ;;
        esac
    else
        case "$key" in
            banner)          printf '%s\n' "=== Cosmic Team | Moto E22 / E22i (borag / borago) Bootloader Unlock [v%s] ===" "$1" ;;
            ver_check)       printf '%s\n' "[*] Local version: v%s | Checking GitHub..." "$1" ;;
            ver_update)      printf '%s\n' "[!] New GitHub version detected (hash %s). Downloading..." "$1" ;;
            ver_same)        printf '%s\n' "[OK] Already on the latest GitHub version." ;;
            ver_skip)        printf '%s\n' "[!] Could not verify remote version; continuing." ;;
            warn_reset)      printf '%s\n' "[WARNING] Unlocking the bootloader WILL factory reset and wipe your data." ;;
            deps_start)      printf '%s\n' "[*] Installing apt dependencies..." ;;
            async_dl)        printf '%s\n' "[*] Downloading mtkclient, DA_BORAG.bin, and patch-proinfo.py asynchronously..." ;;
            dl_wait)         printf '%s\n' "[*] Waiting for background downloads to finish..." ;;
            dl_fail)         printf '%s\n' "[ERROR] One or more asynchronous downloads failed (mtk=%s, da=%s, patch=%s)." "$1" "$2" "$3" ;;
            udev_setup)      printf '%s\n' "[*] Copying and reloading USB udev rules..." ;;
            plug_brom_now)   printf '%s\n' "[!] Plug in the POWERED-OFF phone NOW (no buttons, BROM is running)..." ;;
            step_backup)     printf '%s\n' "[1/4] Backing up critical partitions (proinfo, boot_a/b, vbmeta, seccfg, preloader)..." ;;
            mtk_fail)        printf '%s\n' "[ERROR] mtk.py failed (exit code %s). Check USB / BROM connection." "$1" ;;
            patch_pause)     printf '%s\n' "[!] Confirm the backup finished, then press ENTER to continue patching..." ;;
            missing_backup)  printf '%s\n' "[ERROR] proinfo.bin not found in %s. Connect the phone and run backup again." "$1" ;;
            step_patch)      printf '%s\n' "[2/4] Running patch-proinfo.py..." ;;
            step_flash_pro)  printf '%s\n' "[3/4] Flashing proinfo_patched.bin..." ;;
            step_unlock_sec) printf '%s\n' "[4/4] Unlocking seccfg..." ;;
            missing_pro)     printf '%s\n' "[ERROR] proinfo_patched.bin was not generated by patch-proinfo.py." ;;
            fastboot_check)  printf '%s\n' "[!] Have you already placed CosmicLK.img and twrp-cosmicteam.img in %s?" "$1" ;;
            fastboot_hint)   printf '%s\n' "    Boot phone into Fastboot with USB connected, then press ENTER to continue..." ;;
            missing_img)     printf '%s\n' "[ERROR] You have not placed %s in %s yet." "$1" "$2" ;;
            flash_lk)        printf '%s\n' "[Fastboot 1/2] Flashing CosmicLK.img to lk_a..." ;;
            reboot_bl)       printf '%s\n' "[Fastboot] Rebooting to bootloader..." ;;
            flash_twrp)      printf '%s\n' "[Fastboot 2/2] Flashing twrp-cosmicteam.img to boot_a..." ;;
            done)            printf '%s\n' "[OK] Done. IMEI preserved and silent relock prevented." ;;
        esac
    fi
}

SELF_PATH="$0"
if [ "${COSMIC_IN_NEW_TERM:-0}" != "1" ] && [ -f "$SELF_PATH" ]; then
    LAUNCH_CMD="clear && COSMIC_IN_NEW_TERM=1 sh \"$SELF_PATH\"; exec sh"
    if command -v gnome-terminal >/dev/null 2>&1; then
        gnome-terminal -- sh -c "$LAUNCH_CMD" >/dev/null 2>&1 &
        exit 0
    elif command -v xfce4-terminal >/dev/null 2>&1; then
        xfce4-terminal -e "sh -c '$LAUNCH_CMD'" >/dev/null 2>&1 &
        exit 0
    elif command -v mate-terminal >/dev/null 2>&1; then
        mate-terminal -- sh -c "$LAUNCH_CMD" >/dev/null 2>&1 &
        exit 0
    elif command -v konsole >/dev/null 2>&1; then
        konsole -e sh -c "$LAUNCH_CMD" >/dev/null 2>&1 &
        exit 0
    elif command -v xterm >/dev/null 2>&1; then
        xterm -e sh -c "$LAUNCH_CMD" >/dev/null 2>&1 &
        exit 0
    fi
fi

clear 2>/dev/null || true

check_github_update() {
    msg ver_check "$SCRIPT_VERSION"
    if ! command -v curl >/dev/null 2>&1 || ! command -v sha256sum >/dev/null 2>&1; then
        msg ver_skip
        return 0
    fi
    TMP_REMOTE="$(mktemp)"
    if curl -fsSL --connect-timeout 8 --max-time 20 "$SCRIPT_URL" -o "$TMP_REMOTE" 2>/dev/null; then
        LOCAL_HASH="$(sha256sum "$SELF_PATH" 2>/dev/null | awk '{print $1}')"
        REMOTE_HASH="$(sha256sum "$TMP_REMOTE" 2>/dev/null | awk '{print $1}')"
        SHORT_HASH="$(printf '%s' "$REMOTE_HASH" | cut -c1-8)"
        if [ -n "$LOCAL_HASH" ] && [ -n "$REMOTE_HASH" ] && [ "$LOCAL_HASH" != "$REMOTE_HASH" ]; then
            msg ver_update "$SHORT_HASH"
            cp -f "$TMP_REMOTE" "$SELF_PATH"
            chmod +x "$SELF_PATH"
            rm -f "$TMP_REMOTE"
            exec env COSMIC_IN_NEW_TERM=1 sh "$SELF_PATH"
        else
            msg ver_same
        fi
    else
        msg ver_skip
    fi
    rm -f "$TMP_REMOTE"
}

stream_progress_only() {
    LC_ALL=C awk '
        {
            gsub(/\r/, "\n", $0)
            n = split($0, lines, "\n")
            for (i = 1; i <= n; i++) {
                line = lines[i]
                if (line ~ /\|[[:space:]]*[0-9]+(\.[0-9]+)?%/ || line ~ /\[[=#>-]*[[:space:]]*[0-9]+%\]/ || line ~ /[0-9]+(\.[0-9]+)?%.*\[/) {
                    printf "\r\033[K%s", line
                    fflush()
                }
            }
        }
        END { printf "\n" }
    '
}

install_usb_udev_rules() {
    msg udev_setup
    if [ -d "${MTK_DIR}/mtkclient/Setup/Linux" ]; then
        sudo cp -f "${MTK_DIR}/mtkclient/Setup/Linux/"*.rules /etc/udev/rules.d/ 2>/dev/null || true
    fi
    sudo tee /etc/udev/rules.d/51-mtk-fastboot.rules >/dev/null <<'EOF'
SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="22b8", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", MODE="0666", GROUP="plugdev"
EOF
    sudo chmod 644 /etc/udev/rules.d/*.rules 2>/dev/null || true
    sudo udevadm control --reload-rules
    sudo udevadm trigger --subsystem-match=usb --action=add
}

MTK_RC_FILE="$(mktemp)"
PID_MTK=""
PID_DA=""
PID_PATCH=""
cleanup() {
    for p in "$PID_MTK" "$PID_DA" "$PID_PATCH"; do
        if [ -n "$p" ] && kill -0 "$p" 2>/dev/null; then
            kill "$p" 2>/dev/null || true
        fi
    done
    rm -f "$MTK_RC_FILE" "$MTK_RC_FILE.out"
}
trap cleanup EXIT INT TERM

run_mtk_live() {
    msg plug_brom_now
    : > "$MTK_RC_FILE"
    : > "$MTK_RC_FILE.out"
    (
        cd "$MTK_DIR"
        python3 mtk.py "$@" >"$MTK_RC_FILE.out" 2>&1
        printf '%s' "$?" > "$MTK_RC_FILE"
    ) &
    MTK_PID=$!
    tail -n +1 -f "$MTK_RC_FILE.out" 2>/dev/null | stream_progress_only &
    TAIL_PID=$!
    wait "$MTK_PID" || true
    sleep 0.2
    kill "$TAIL_PID" 2>/dev/null || true
    wait "$TAIL_PID" 2>/dev/null || true
    RC="$(cat "$MTK_RC_FILE" 2>/dev/null || echo 1)"
    if [ "$RC" -ne 0 ]; then
        msg mtk_fail "$RC"
        exit "$RC"
    fi
}

msg banner "$SCRIPT_VERSION"
check_github_update
msg warn_reset

mkdir -p "$WORK_DIR" "$BACKUP_DIR"

msg deps_start
sudo sed -i '/^deb cdrom:/s/^/#/' /etc/apt/sources.list /etc/apt/sources.list.d/*.list 2>/dev/null || true
sudo sed -i '/^URIs: cdrom:/s/^/#/' /etc/apt/sources.list.d/*.sources 2>/dev/null || true
sudo apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    git python3 python3-pip python3-usb curl android-tools-fastboot libusb-1.0-0-dev udev

msg async_dl
export GIT_TERMINAL_PROMPT=0
if [ -d "$MTK_DIR/.git" ]; then
    (timeout 300 git -C "$MTK_DIR" pull --ff-only -q) &
    PID_MTK=$!
else
    rm -rf "$MTK_DIR"
    (timeout 300 git clone --depth=1 -q "$MTKCLIENT_REPO" "$MTK_DIR") &
    PID_MTK=$!
fi

(curl -fsSL --connect-timeout 15 --max-time 240 "$DA_URL" -o "${WORK_DIR}/DA_BORAG.bin.part") &
PID_DA=$!

(curl -fsSL --connect-timeout 15 --max-time 120 "$PATCHER_URL" -o "${WORK_DIR}/patch-proinfo.py.part") &
PID_PATCH=$!

msg dl_wait
RC_MTK=0
RC_DA=0
RC_PATCH=0
wait "$PID_MTK"   || RC_MTK=$?
PID_MTK=""
wait "$PID_DA"    || RC_DA=$?
PID_DA=""
wait "$PID_PATCH" || RC_PATCH=$?
PID_PATCH=""

if [ "$RC_MTK" -ne 0 ] || [ "$RC_DA" -ne 0 ] || [ "$RC_PATCH" -ne 0 ]; then
    msg dl_fail "$RC_MTK" "$RC_DA" "$RC_PATCH"
    exit 1
fi

mv -f "${WORK_DIR}/DA_BORAG.bin.part" "${MTK_DIR}/DA_BORAG.bin"
mv -f "${WORK_DIR}/patch-proinfo.py.part" "${WORK_DIR}/patch-proinfo.py"
chmod +x "${WORK_DIR}/patch-proinfo.py"

install_usb_udev_rules

msg step_backup
run_mtk_live rl proinfo,boot_a,boot_b,vbmeta,vbmeta_vendor,seccfg,preloader \
    --loader=DA_BORAG.bin --out-dir="$BACKUP_DIR"

printf '%s\n' ""
msg patch_pause
read -r _ </dev/tty

if [ ! -f "${BACKUP_DIR}/proinfo.bin" ] && [ ! -f "${MTK_DIR}/proinfo.bin" ]; then
    msg missing_backup "$BACKUP_DIR"
    exit 1
fi

msg step_patch
export BACKUP_DIR
(
    cd "$WORK_DIR"
    python3 "${WORK_DIR}/patch-proinfo.py"
)

PATCHED_PROINFO=""
for candidate in \
    "${WORK_DIR}/proinfo_patched.bin" \
    "${MTK_DIR}/proinfo_patched.bin" \
    "${BACKUP_DIR}/proinfo_patched.bin"
do
    if [ -f "$candidate" ]; then
        PATCHED_PROINFO="$candidate"
        break
    fi
done

if [ -z "$PATCHED_PROINFO" ]; then
    msg missing_pro
    exit 1
fi

msg step_flash_pro
run_mtk_live w proinfo "$PATCHED_PROINFO" --loader=DA_BORAG.bin

msg step_unlock_sec
run_mtk_live da seccfg unlock --loader=DA_BORAG.bin

printf '%s\n' ""
msg fastboot_check "$WORK_DIR"
printf '%s\n' "  - ${WORK_DIR}/CosmicLK.img"
printf '%s\n' "  - ${WORK_DIR}/twrp-cosmicteam.img"
msg fastboot_hint
read -r _ </dev/tty

for img in CosmicLK.img twrp-cosmicteam.img; do
    if [ ! -f "${WORK_DIR}/${img}" ]; then
        msg missing_img "$img" "$WORK_DIR"
        exit 1
    fi
done

msg flash_lk
fastboot flash lk_a "${WORK_DIR}/CosmicLK.img" 2>&1 | stream_progress_only

msg reboot_bl
fastboot reboot bootloader

msg flash_twrp
fastboot flash boot_a "${WORK_DIR}/twrp-cosmicteam.img" 2>&1 | stream_progress_only

msg done
