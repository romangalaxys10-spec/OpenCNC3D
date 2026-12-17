#!/usr/bin/env python3
"""Apply OpenCNC3D macOS Companion FX keys. Idempotent.

Usage: apply-fx-keys.py [path/to/opencnc3d-fx.cfg]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

# hidpi MUST carry "# was 0" or the game's config loader treats an unmarked 1
# as the old default and forces it back to 0.
KEYS = {
    "enh_textures": "1",
    "enh_tree_toggle": "1",
    "enh_world_detail": "1",
    "aa_mode": "1.00000",
    "taa_feedback": "0.90000",
    "taa_sharpen": "0.35000",
    "taa_reactive": "0.85000",
    "hidpi": "1    # was 0",
    "display_mode": "2.00000",
    "res_w": "1920.00000",
    "res_h": "1200.00000",
    "vsync": "1.00000",
    "ss_scale": "1.00000",
    "dos_classic": "0",
    "enabled": "1",
}


def main(argv: list[str]) -> int:
    path = Path(argv[1]) if len(argv) > 1 else Path("opencnc3d-fx.cfg")
    text = path.read_text() if path.exists() else ""
    seen: set[str] = set()
    out: list[str] = []
    line_re = re.compile(r"^(\s*)([A-Za-z_][A-Za-z0-9_.]*)(\s+)(-?[0-9.]+).*$")
    for line in text.splitlines():
        m = line_re.match(line)
        if m and m.group(2) in KEYS:
            key = m.group(2)
            seen.add(key)
            out.append(f"{key:<18} {KEYS[key]}")
        else:
            out.append(line)
    missing = [k for k in KEYS if k not in seen]
    if missing:
        if out and out[-1].strip():
            out.append("")
        out.append("# ---- OpenCNC3D macOS Companion (TAA + Retina) ----")
        for key in missing:
            out.append(f"{key:<18} {KEYS[key]}")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(out) + "\n")
    print(f"wrote {path}: {len(seen)} replaced, {len(missing)} appended")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
