#!/usr/bin/env bash
# OpenCNC3D macOS — one-line bootstrap. No git clone required.
#
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/romangalaxys10-spec/OpenCNC3D/main/companion/bootstrap.sh)"
#
# Downloads the OFFICIAL Dawn3D player package from opencnc3d.com (SHA-256
# verified), the MetalFX companion from the GitHub release, applies the
# TAA+Retina preset, and writes PLAY-METALFX.command.
#
# This script does not host game data.
set -euo pipefail

DEST="${OPEN_CNC_DEST:-$HOME/Applications/OpenCNC3D}"
case "$DEST" in
  "$HOME/Applications/OpenCNC3D"|"$HOME/Applications/OpenCNC3D/") ;;
  "$HOME"/Applications/OpenCNC3D*) ;;
  *) echo "Refusing OPEN_CNC_DEST='$DEST'" >&2; exit 2 ;;
esac

log()  { printf '\033[1;36m[ocnc]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[ocnc]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[ocnc]\033[0m %s\n' "$*" >&2; exit 1; }

[[ ${EUID:-$(id -u)} -eq 0 ]] && die "Do not run as root."
[[ "$(uname -s)" == "Darwin" ]] || die "macOS only."
[[ "$(uname -m)" == "arm64" ]] || die "Apple Silicon required."
[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 14 ] || die "macOS 14+ required."

WORK="$(mktemp -d /tmp/ocnc-bootstrap.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

log "OpenCNC3D bootstrap → $DEST"

# --- official package -------------------------------------------------------
log "reading opencnc3d.com/api/builds…"
python3 - "$WORK" <<'PY'
import json, os, sys, urllib.request, hashlib
work = sys.argv[1]
UA = {"User-Agent": "opencnc3d-bootstrap/1.0"}

def get(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()

d = json.loads(get("https://opencnc3d.com/api/builds"))
latest = d["latest"]
assets = latest["assets"]
parts = sorted(
    [a for a in assets
     if a.get("platform") == "macos" and a.get("kind") == "part"
     and a["name"].startswith("OpenCNC3D-macos-")],
    key=lambda a: a["name"],
)
manifest = next(a for a in assets if a.get("kind") == "manifest")
print("latest", latest["tag"], "parts", len(parts))

def fetch(asset, dest):
    url = f"https://opencnc3d.com/api/download?asset={asset['id']}"
    print("GET", asset["name"], f"{asset['size']/1e6:.1f} MB")
    data = get(url)
    if len(data) != asset["size"]:
        raise SystemExit(f"{asset['name']}: {len(data)} != {asset['size']}")
    open(dest, "wb").write(data)

fetch(manifest, os.path.join(work, "manifest.txt"))
whole = None
for line in open(os.path.join(work, "manifest.txt")):
    if line.startswith("macos_full "):
        whole = line.split()[2]
if not whole:
    raise SystemExit("no macos_full sha in manifest")

paths = []
for a in parts:
    p = os.path.join(work, a["name"])
    fetch(a, p)
    paths.append(p)

joined = os.path.join(work, "game.zip")
with open(joined, "wb") as out:
    for p in paths:
        out.write(open(p, "rb").read())
h = hashlib.sha256(open(joined, "rb").read()).hexdigest()
print("sha256", h)
if h != whole:
    raise SystemExit("SHA-256 mismatch")
print("SHA-256 OK")
open(os.path.join(work, "zip"), "w").write(joined)
PY

ZIP=$(cat "$WORK/zip")
log "official package verified"
mkdir -p "$WORK/un" "$DEST"
unzip -q "$ZIP" -d "$WORK/un"
SRC="$(find "$WORK/un" -maxdepth 1 -type d -name 'OpenCNC3D-macos-*' | head -1)"
[ -n "$SRC" ] || die "unexpected zip layout"
ditto "$SRC" "$DEST"
if xattr -l "$DEST/OpenCNC3D.app" 2>/dev/null | grep -q com.apple.quarantine; then
  warn "clearing quarantine on SHA-verified official app (publisher is unsigned)"
  xattr -rd com.apple.quarantine "$DEST" 2>/dev/null || true
fi

# --- MetalFX companion from GitHub release ----------------------------------
log "fetching MetalFX Screen Upscaler…"
UPSR="$HOME/Applications/MetalFX Screen Upscaler.app"
mkdir -p "$WORK/mfx"
# The app is 56 KB; try GitHub release, then GitLab.
MFX_URLS=(
  "https://github.com/romangalaxys10-spec/OpenCNC3D/releases/download/v1.0.0/MetalFX-Screen-Upscaler-macos.zip"
  "https://gitlab.com/ryzen.advanced/opencnc3d-macos-companion/uploads/dd0de711e056d1f317e7c46a6346374a/MetalFX-Screen-Upscaler-macos.zip"
)
ok=""
for u in "${MFX_URLS[@]}"; do
  if curl -fL --max-time 60 -o "$WORK/mfx.zip" "$u"; then
    ok="$u"
    break
  fi
done
if [ -n "$ok" ] && [ -s "$WORK/mfx.zip" ]; then
  unzip -q -o "$WORK/mfx.zip" -d "$HOME/Applications"
  xattr -rd com.apple.quarantine "$UPSR" 2>/dev/null || true
  log "MetalFX installed"
else
  warn "MetalFX zip unreachable — build later from companion/metalfx-companion"
fi

# --- FX preset (self-contained, no repo checkout) ---------------------------
log "applying TAA + Retina keys"
python3 - "$DEST/opencnc3d-fx.cfg" <<'PY'
import re, sys
from pathlib import Path
p = Path(sys.argv[1])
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
}
text = p.read_text() if p.exists() else ""
seen=set(); out=[]
for line in text.splitlines():
    m = re.match(r"^(\s*)([A-Za-z_][A-Za-z0-9_.]*)(\s+)(-?[0-9.]+).*$", line)
    if m and m.group(2) in KEYS:
        seen.add(m.group(2))
        out.append(f"{m.group(2):<18} {KEYS[m.group(2)]}")
    else:
        out.append(line)
missing = [k for k in KEYS if k not in seen]
if missing:
    out += ["", "# OpenCNC3D macOS Companion"] + [f"{k:<18} {KEYS[k]}" for k in missing]
p.write_text("\n".join(out) + "\n")
print("fx keys ok")
PY

# --- launcher ---------------------------------------------------------------
cat > "$DEST/PLAY-METALFX.command" <<EOF
#!/bin/sh
set -e
DIR="$DEST"
UPSR="$UPSR"
if ! pgrep -f "opencnc3d --menupack" >/dev/null 2>&1; then
  cd "\$DIR"
  nohup ./opencnc3d --menupack dosmenu.pack --cameos cameos.pack \\
    --dospack dossidebar.pack --dosinf dosinfantry.pack \\
    --dylib ./TiberianDawn.dylib --dir ./missions/ --content ./content/ \\
    --w 1600 --h 960 > /tmp/opencnc3d-play.log 2>&1 &
  echo "OpenCNC3D pid \$!"
  sleep 2
else
  echo "OpenCNC3D already running"
fi
if [ -x "\$UPSR/Contents/MacOS/MetalFXUpscaler" ]; then
  open -a "\$UPSR" --args --ingame --auto
  echo "MetalFX launched (--ingame --auto)"
else
  echo "MetalFX missing; game still starts" >&2
fi
EOF
chmod +x "$DEST/PLAY-METALFX.command"

cat <<EOF

  ┌────────────────────────────────────────────────────────────┐
  │  OpenCNC3D installed
  │  $DEST
  │
  │  Play:  ~/Applications/OpenCNC3D/PLAY-METALFX.command
  │
  │  MetalFX first run:
  │    System Settings → Privacy & Security → Screen Recording
  │    → enable MetalFX Screen Upscaler, then rerun Play
  └────────────────────────────────────────────────────────────┘

EOF
log "done"
