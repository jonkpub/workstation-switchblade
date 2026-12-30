"""Validate only the unpaired, portable build outputs."""
import hashlib
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[1]
out = root / ".build"
receipt = (out / "switchblade-sdk").read_text()
module = (out / "switchblade-template.wasm").read_bytes()
manifest = (out / "switchblade.toml").read_bytes()
if (not re.fullmatch(r"v\d+\.\d+\.\d+ [0-9a-f]{40} [0-9a-f]{64}\n", receipt)
        or hashlib.sha256(module).hexdigest() != receipt.split()[2]
        or not module.startswith(b"\0asm\x01\0\0\0")
        or module.count(b"DOTFILES_LOCAL_KEY_V1".ljust(64, b"~")) != 1
        or manifest != (root / "plugin/switchblade.toml").read_bytes()
        or b'http = ["http://127.0.0.1:47651"]' not in manifest
        or manifest.count(b"[[widgets]]") != 6):
    sys.exit("Unpaired extension validation failed")
print("Verified unpaired module, manifest and SDK receipt:", receipt.split()[0])
