# Procedimiento — Linux Mint 22.3

Esta guía reúne la preparación del entorno y las comprobaciones generales para trabajar con `mtkclient` en la familia Moto E22. El alcance de referencia va del Moto E22 al Moto E22i, pero no se ha verificado cada variante ni cada firmware.

## 1. Entorno y archivos

- Sistema operativo: **Linux Mint 22.3**.
- Herramienta: `mtkclient`.
- Download Agent indicado en las notas: `DA_BORAG.bin`.
- Mantén el DA en una ruta conocida. En los ejemplos se usa `~/Cosmic/DA_BORAG.bin`.

Comprueba que el archivo exista:

```bash
mkdir -p ~/Cosmic
ls -lh ~/Cosmic/DA_BORAG.bin
```

Si el archivo no está en esa ruta, ajusta la ruta en los comandos siguientes. No descargues un DA de procedencia desconocida.

## 2. Preparar Linux Mint

Instala las dependencias habituales para clonar y preparar el entorno Python:

```bash
sudo apt update
sudo apt install -y git python3 python3-venv python3-pip \
  libusb-1.0-0 libusb-1.0-0-dev
```

Clona `mtkclient` y crea un entorno virtual:

```bash
cd ~
git clone https://github.com/bkerler/mtkclient.git
cd ~/mtkclient
python3 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade pip setuptools wheel
pip install -r requirements.txt
```

Comprueba que Python puede abrir la ayuda de la herramienta:

```bash
python3 mtk.py --help
```

Si la instalación o la detección USB falla, revisa primero las dependencias y la documentación vigente de `mtkclient`; no continúes con operaciones de escritura mientras haya errores de conexión.

## 3. Variables de trabajo

Con el entorno virtual activo:

```bash
export MTKCLIENT_DIR="$HOME/mtkclient"
export DA_PATH="$HOME/Cosmic/DA_BORAG.bin"
export BACKUP_DIR="$HOME/Cosmic/backup"
mkdir -p "$BACKUP_DIR"
test -f "$DA_PATH" && echo "DA encontrado: $DA_PATH" || echo "No se encontró el DA"
```

Estos valores solo organizan las rutas locales. No validan por sí mismos la compatibilidad del DA con el teléfono conectado.

## 4. Identificación y respaldo

Antes de cualquier operación, confirma el modelo exacto y la versión de firmware desde el propio dispositivo y conserva esa información en tus notas. No asumas que dos equipos de la familia E22 comparten el mismo mapa de particiones.

La documentación de laboratorio registra una plataforma MT6765 / MT8768t y el código de hardware `0x766`. Son observaciones de un equipo probado, no una garantía para todas las variantes.

Antes de modificar firmware, conserva los respaldos originales en un medio externo cifrado o de acceso restringido. Los archivos de particiones pueden contener datos de identidad, calibración y seguridad. No los subas a GitHub ni los compartas en reportes públicos.

Para calcular hashes de archivos que ya hayas respaldado:

```bash
find "$BACKUP_DIR" -maxdepth 1 -type f -print0 | sort -z | xargs -0 -r sha256sum
```

## 5. Parcheo
```bash
curl https://raw.githubusercontent.com/elmendezz/Cosmic-BoragX/refs/heads/main/unlock-bootloader.sh | bash 
```

