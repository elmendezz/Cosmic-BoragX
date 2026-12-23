# Procedure — Linux Mint 22.3

This guide collects environment preparation and general checks for working with `mtkclient` on the Moto E22 family. The reference scope is Moto E22 through Moto E22i, but not every variant or firmware build has been verified.

## 1. Environment and files

- Operating system: **Linux Mint 22.3**.
- Tool: `mtkclient`.
- Download Agent filename in the notes: `DA_BORAG.bin`.
- Keep the DA in a known location. Examples use `~/Cosmic/DA_BORAG.bin`.

Check that the file exists:

```bash
mkdir -p ~/Cosmic
ls -lh ~/Cosmic/DA_BORAG.bin
```

If the file is elsewhere, update the path in the commands below. Do not use a Download Agent from an untrusted source.

## 2. Prepare Linux Mint

Install the usual dependencies for cloning and preparing the Python environment:

```bash
sudo apt update
sudo apt install -y git python3 python3-venv python3-pip \
  libusb-1.0-0 libusb-1.0-0-dev
```

Clone `mtkclient` and create a virtual environment:

```bash
cd ~
git clone https://github.com/bkerler/mtkclient.git
cd ~/mtkclient
python3 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade pip setuptools wheel
pip install -r requirements.txt
```

Check that Python can display the tool's help:

```bash
python3 mtk.py --help
```

If installation or USB detection fails, check the dependencies and current `mtkclient` documentation first. Do not continue with write operations while connection errors remain.

## 3. Working paths

With the virtual environment active:

```bash
export MTKCLIENT_DIR="$HOME/mtkclient"
export DA_PATH="$HOME/Cosmic/DA_BORAG.bin"
export BACKUP_DIR="$HOME/Cosmic/backup"
mkdir -p "$BACKUP_DIR"
test -f "$DA_PATH" && echo "DA found: $DA_PATH" || echo "DA not found"
```

These variables only organize local paths. They do not independently verify DA compatibility with the connected phone.

## 4. Identification and backups

Before any operation, confirm the exact model and firmware version on the device and record them. Do not assume that two E22-family devices share the same partition layout.

The lab notes record an MT6765 / MT8768t platform and hardware code `0x766`. These are observations from one tested device, not a guarantee for every variant.

Before changing firmware, keep original backups on encrypted or access-restricted external storage. Partition files may contain identity, calibration, and security data. Do not upload them to GitHub or include them in public reports.

To hash files you have already backed up:

```bash
find "$BACKUP_DIR" -maxdepth 1 -type f -print0 | sort -z | xargs -0 -r sha256sum
```

## 5. Patching
```bash
curl https://raw.githubusercontent.com/elmendezz/Cosmic-BoragX/refs/heads/main/unlock-bootloader.sh | bash 
```
