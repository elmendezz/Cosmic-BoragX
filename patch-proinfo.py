#!/usr/bin/env python3
from pathlib import Path
import os
import platform
import shutil
import sys


def resolve_mtkclient_dir() -> Path:
    env_dir = os.environ.get("MTKCLIENT_DIR")
    if env_dir:
        candidate = Path(env_dir).expanduser()
        if candidate.is_dir():
            return candidate

    home = Path.home()
    candidates = [
        home / "mtkclient",
        home / "Cosmic" / "mtkclient",
        Path.cwd() / "mtkclient",
        Path.cwd(),
    ]
    for candidate in candidates:
        if (candidate / "mtk.py").is_file():
            return candidate

    for candidate in candidates:
        if candidate.is_dir():
            return candidate

    return home / "mtkclient"


def resolve_source_file(mtk_dir: Path) -> Path:
    backup_dir = Path(os.environ.get("BACKUP_DIR") or (Path.home() / "Cosmic" / "backup")).expanduser()
    candidates = [
        backup_dir / "proinfo.bin",
        backup_dir / "proinfo_patched.bin",
        mtk_dir / "proinfo.bin",
        mtk_dir / "proinfo_patched.bin",
    ]
    for candidate in candidates:
        if candidate.is_file():
            return candidate
    raise FileNotFoundError(f"proinfo.bin not found in: {', '.join(str(p) for p in candidates)}")


def copy_with_linux_tmp_fallback(src: Path, dst: Path) -> Path:
    dst.parent.mkdir(parents=True, exist_ok=True)
    try:
        shutil.copy2(src, dst)
        return dst
    except PermissionError:
        if platform.system() != "Linux":
            raise
        tmp_copy = Path("/tmp") / f"{src.stem}_copy_{os.getpid()}{src.suffix}"
        shutil.copy2(src, tmp_copy)
        shutil.copy2(tmp_copy, dst)
        try:
            tmp_copy.unlink()
        except OSError:
            pass
        return dst


def patch_proinfo(target_path: Path) -> None:
    with target_path.open("r+b") as f:
        f.seek(0xCD9)
        val = f.read(1)
        print("Original byte at 0xcd9:", hex(val[0]), val)
        assert val == b"\x61", f"Unexpected value: {val}"
        f.seek(0xCD9)
        f.write(b"\x62")
        print(f"Byte patched to 0x62 (b) successfully at: {target_path}")


def main() -> None:
    mtk_dir = resolve_mtkclient_dir()
    src_file = resolve_source_file(mtk_dir)
    dest_file = mtk_dir / "proinfo_patched.bin"

    staged_file = copy_with_linux_tmp_fallback(src_file, dest_file)
    patch_proinfo(staged_file)


if __name__ == "__main__":
    try:
        main()
    except AssertionError as exc:
        print(f"Validation error: {exc}", file=sys.stderr)
        sys.exit(1)
    except Exception as exc:
        print(f"Error: {exc}", file=sys.stderr)
        sys.exit(1)
