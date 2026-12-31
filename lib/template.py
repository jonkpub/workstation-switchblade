"""Verify an unpaired Switchblade template and export its public files."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import stat
import sys
import tomllib

ROOT = Path(__file__).resolve().parents[1]
FILES = ("switchblade-sdk", "switchblade-template.wasm", "switchblade.toml")


def read(path):
    info = path.lstat()
    if (path.resolve() != path or not stat.S_ISREG(info.st_mode) or info.st_nlink != 1
            or info.st_size > 32 * 1024 * 1024):
        sys.exit(f"Unsafe template input: {path.name}")
    return path.read_bytes()


def verify(paths=None):
    paths = paths or [ROOT / ".build" / name for name in FILES]
    receipt, module, manifest = (read(p.absolute()) for p in paths)
    match = re.fullmatch(rb"(v\d+\.\d+\.\d+) [0-9a-f]{40} ([0-9a-f]{64})\n", receipt)
    if (not match or hashlib.sha256(module).hexdigest().encode() != match[2]
            or not module.startswith(b"\0asm\x01\0\0\0")
            or b"DOTFILES_LOCAL_KEY_V1" in module or b"127.0.0.1:47651" in module
            or b"X-Workspace-Key" in module
            or manifest != read(ROOT / "plugin/switchblade.toml")
            or tomllib.loads(manifest.decode())["capabilities"].get("http")
            or manifest.count(b"[[widgets]]") != 6):
        sys.exit("Unpaired extension validation failed")
    print("Verified static no-HTTP module, manifest and SDK receipt:", match[1].decode())
    return dict(zip(FILES, (receipt, module, manifest)))


def sums(files):
    return "".join(f"{hashlib.sha256(data).hexdigest()}  {name}\n"
                   for name, data in files.items()).encode()


def export(files, path):
    if not path.is_absolute() or path.resolve() != path or path.is_symlink() or path.exists():
        sys.exit("Export needs a new, canonical absolute directory")
    os.umask(0o077)
    path.mkdir(mode=0o700)
    checks = sums(files)
    # An incomplete export never gets a valid checksum file.
    for name, data in {**files, "SHA256SUMS": checks}.items():
        with (path / name).open("xb") as fh:
            fh.write(data)
    print("Exported unpaired template:", path)
    print("SHA256SUMS digest:", hashlib.sha256(checks).hexdigest())


def verify_export(path):
    if not path.is_absolute() or path.resolve() != path or not path.is_dir():
        sys.exit("Expected a canonical absolute export directory")
    files = verify([path / name for name in FILES])
    if read(path / "SHA256SUMS") != sums(files):
        sys.exit("Export checksum mismatch")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--candidate", nargs=3, type=Path, help=argparse.SUPPRESS)
    group.add_argument("--export", type=Path)
    group.add_argument("--verify-export", type=Path)
    args = parser.parse_args()
    if args.verify_export:
        verify_export(args.verify_export)
    else:
        data = verify(args.candidate)
        if args.export:
            export(data, args.export)
