from __future__ import annotations

import base64
import gzip
from pathlib import Path

ROOT = Path.cwd().resolve()
SOURCE_ROOT = (ROOT / ".binary-uploads").resolve()
ASSET_ROOT = ROOT / "assets"
MAX_BINARY_BYTES = 90 * 1024 * 1024

if not SOURCE_ROOT.is_dir():
    raise SystemExit("Missing .binary-uploads directory.")
files = sorted(SOURCE_ROOT.rglob("*.b64"))
if not files:
    raise SystemExit("No .b64 files found in .binary-uploads.")
for source in files:
    if source.is_symlink():
        raise SystemExit(f"Refusing symlink source: {source}")
    relative = source.relative_to(SOURCE_ROOT)
    if not relative.parts or any(part in {".", ".."} for part in relative.parts):
        raise SystemExit(f"Invalid source path: {source}")
    destination = ASSET_ROOT / relative.with_suffix("")
    resolved_assets = ASSET_ROOT.resolve()
    resolved_parent = destination.parent.resolve()
    if resolved_parent != resolved_assets and resolved_assets not in resolved_parent.parents:
        raise SystemExit(f"Destination escapes assets/: {destination}")
    if destination.is_symlink():
        raise SystemExit(f"Refusing symlink destination: {destination}")
    encoded = b"".join(source.read_bytes().split())
    try:
        data = base64.b64decode(encoded, validate=True)
    except Exception as error:
        raise SystemExit(f"Invalid base64 in {source}: {error}") from error
    if len(data) > MAX_BINARY_BYTES:
        raise SystemExit(f"Decoded file exceeds 90 MiB: {source}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(data)
    source.unlink()
    print(f"Decoded {relative} -> {destination.relative_to(ROOT)} ({len(data)} bytes)")

# Compressed text/code uploads use .gz.b64; restore their readable form after base64 decode.
for compressed in sorted(ASSET_ROOT.rglob("*.gz")):
    if compressed.is_symlink():
        raise SystemExit(f"Refusing symlink archive: {compressed}")
    target = compressed.with_suffix("")
    if target.is_symlink():
        raise SystemExit(f"Refusing symlink destination: {target}")
    try:
        data = gzip.decompress(compressed.read_bytes())
    except Exception as error:
        raise SystemExit(f"Invalid gzip file {compressed}: {error}") from error
    if len(data) > MAX_BINARY_BYTES:
        raise SystemExit(f"Expanded text/code exceeds 90 MiB: {compressed}")
    target.write_bytes(data)
    compressed.unlink()
    print(f"Expanded {compressed.relative_to(ROOT)} -> {target.relative_to(ROOT)} ({len(data)} bytes)")
