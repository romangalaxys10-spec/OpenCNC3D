#!/usr/bin/env bash
# OpenCNC3D macOS Companion installer.
#
# Downloads the OFFICIAL OpenCNC3D macOS package from opencnc3d.com,
# verifies SHA-256 against the publisher manifest, extracts it, applies
# the TAA+Retina preset, and builds the MetalFX companion.
#
# This script never hosts game data. It is a verified downloader.
# It does not delete existing installs: new files overlay, saves stay.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

SITE="https://opencnc3d.com"
DEST="${OPEN_CNC_DEST:-$HOME/Applications/OpenCNC3D}"

# Only this one path (or a path that is already an OpenCNC3D folder under home).
case "$DEST" in
  "$HOME/Applications/OpenCNC3D"|"$HOME/Applications/OpenCNC3D/") ;;
  "$HOME"/Applications/OpenCNC3D*) ;;
  *) echo "Refusing OPEN_CNC_DEST='$DEST'. Use the default ~/Applications/OpenCNC3D." >&2; exit 2 ;;
esac

log()  { printf '\033[1;36m[companion]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[companion]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[companion]\033[0m %s\n' "$*" >&2; exit 1; }

[[ ${EUID:-$(id -u)} -eq 0 ]] && die "Do not run as root. Install goes to ~/Applications."
[[ "$(uname -s)" == "Darwin" ]] || die "This installer is macOS only."
[[ "$(uname -m)" == "arm64" ]] || die "Apple Silicon (arm64) required."
MAC_MAJOR=$(sw_vers -productVersion | cut -d. -f1)
if [ "$MAC_MAJOR" -lt 14 ]; then
  die "macOS 14 (Sonoma) or newer required. This Mac reports $(sw_vers -productVersion)."
fi

log "OpenCNC3D macOS Companion"
log "host $(sw_vers -productVersion) $(uname -m) → $DEST"

WORK="$(mktemp -d /tmp/opencnc3d-companion.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

log "asking $SITE/api/builds for the newest macOS package…"
python3 - "$WORK/builds.json" <<'PY'
import json, sys, urllib.request
req = urllib.request.Request(
    "https://opencnc3d.com/api/builds",
    headers={"User-Agent": "opencnc3d-macos-companion/1.0"},
)
with urllib.request.urlopen(req, timeout=30) as r:
    d = json.load(r)
open(sys.argv[1], "w").write(json.dumps(d))
print("latest", d["latest"]["tag"], "published", d["latest"]["published"])
PY

python3 - "$WORK/builds.json" "$WORK/plan.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
latest = d["latest"]
assets = latest["assets"]
parts = [a for a in assets
         if a.get("platform") == "macos"
         and a.get("kind") == "part"
         and a["name"].startswith("OpenCNC3D-macos-")]
if not parts:
    raise SystemExit("no macOS full zip parts in /api/builds")
parts.sort(key=lambda a: a["name"])
manifest = next((a for a in assets if a.get("kind") == "manifest"), None)
if not manifest:
    raise SystemExit("no manifest asset")
plan = {"tag": latest["tag"], "published": latest["published"],
        "manifest": manifest, "parts": parts}
json.dump(plan, open(sys.argv[2], "w"), indent=2)
print("plan tag", plan["tag"], "parts", len(parts))
for a in parts:
    print("  part", a["name"], a["size"], "id", a["id"])
print("  manifest", manifest["name"], "id", manifest["id"])
PY

python3 - "$WORK" <<'PY'
import json, sys, os, urllib.request, hashlib
work = sys.argv[1]
plan = json.load(open(os.path.join(work, "plan.json")))

def fetch(asset, dest):
    url = f"https://opencnc3d.com/api/download?asset={asset['id']}"
    print("GET", asset["name"], f"{asset['size']/1e6:.1f} MB")
    req = urllib.request.Request(
        url, headers={"User-Agent": "opencnc3d-macos-companion/1.0"}
    )
    with urllib.request.urlopen(req, timeout=60) as r, open(dest, "wb") as f:
        got = 0
        while True:
            chunk = r.read(1 << 20)
            if not chunk:
                break
            f.write(chunk)
            got += len(chunk)
    size = os.path.getsize(dest)
    if size != asset["size"]:
        raise SystemExit(f"{asset['name']}: {size} bytes, expected {asset['size']}")
    print("  ok", size)

fetch(plan["manifest"], os.path.join(work, "manifest.txt"))
whole = None
for line in open(os.path.join(work, "manifest.txt")):
    if line.startswith("macos_full "):
        whole = line.split()[2]
        break
if not whole:
    raise SystemExit("manifest missing macos_full sha256")

paths = []
for asset in plan["parts"]:
    dest = os.path.join(work, asset["name"])
    fetch(asset, dest)
    h = hashlib.sha256()
    with open(dest, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    print("  sha256", h.hexdigest()[:16] + "…")
    paths.append(dest)

joined = os.path.join(work, "OpenCNC3D-macos-full.zip")
with open(joined, "wb") as out:
    for p in paths:
        with open(p, "rb") as src:
            while True:
                chunk = src.read(1 << 22)
                if not chunk:
                    break
                out.write(chunk)
h = hashlib.sha256()
with open(joined, "rb") as f:
    for chunk in iter(lambda: f.read(1 << 22), b""):
        h.update(chunk)
got = h.hexdigest()
print("joined sha256", got)
print("expected      ", whole)
if got != whole:
    raise SystemExit("SHA-256 mismatch — refusing to install")
print("SHA-256 OK")
open(os.path.join(work, "zip_path"), "w").write(joined)
PY

ZIP=$(cat "$WORK/zip_path")
log "official package verified"

log "extracting…"
mkdir -p "$WORK/unpacked" "$DEST"
unzip -q "$ZIP" -d "$WORK/unpacked"
SRC="$(find "$WORK/unpacked" -maxdepth 1 -type d -name 'OpenCNC3D-macos-*' | head -1)"
[ -n "$SRC" ] || die "unexpected zip layout"

# Overlay onto the existing folder. Saves, settings and user maps stay.
# We do not rm -rf the destination.
ditto "$SRC" "$DEST"
find "$DEST" -name '.DS_Store' -delete 2>/dev/null || true

# Official packages are unsigned. After SHA-256 matched, strip quarantine
# the same way opencnc3d.com's Mac README tells players to. No SIP/AMFI changes.
if xattr -l "$DEST/OpenCNC3D.app" 2>/dev/null | grep -q com.apple.quarantine; then
  warn "clearing com.apple.quarantine on the SHA-verified official app (publisher instruction)"
  xattr -rd com.apple.quarantine "$DEST" 2>/dev/null || true
fi

log "applying TAA + Retina preset"
python3 "$ROOT/scripts/apply-fx-keys.py" "$DEST/opencnc3d-fx.cfg" || \
  warn "fx keys not applied — apply presets/fx-keys.txt by hand"

log "building MetalFX Screen Upscaler"
if command -v swiftc >/dev/null 2>&1; then
  (cd "$ROOT/metalfx-companion" && ./build.sh)
  UPS="$HOME/Applications/MetalFX Screen Upscaler.app"
  if [ -d "$UPS" ]; then
    mv "$UPS" "$UPS.old-$(date +%s)"
  fi
  cp -R "$ROOT/metalfx-companion/build/MetalFX Screen Upscaler.app" "$HOME/Applications/"
  xattr -rd com.apple.quarantine "$HOME/Applications/MetalFX Screen Upscaler.app" 2>/dev/null || true
else
  warn "swiftc not found — skip MetalFX build (install Xcode Command Line Tools)"
fi

log "writing PLAY-METALFX.command"
sed -e "s|__GAME_DIR__|$DEST|g" \
    -e "s|__UPSCALER__|$HOME/Applications/MetalFX Screen Upscaler.app|g" \
    "$ROOT/scripts/PLAY-METALFX.command.in" > "$DEST/PLAY-METALFX.command"
chmod +x "$DEST/PLAY-METALFX.command"

TAG=$(python3 -c "import json;print(json.load(open('$WORK/plan.json'))['tag'])")
cat <<EOF

  ┌──────────────────────────────────────────────────────────────┐
  │  OpenCNC3D $TAG
  │  $DEST
  │
  │  Play:            PLAY-METALFX.command
  │                    or open OpenCNC3D.app
  │
  │  First MetalFX:   System Settings → Privacy & Security
  │                    → Screen Recording → MetalFX Screen Upscaler
  │                    then rerun PLAY-METALFX.command
  │
  │  Game data:       official package. Not hosted in this repo.
  └──────────────────────────────────────────────────────────────┘

EOF
log "done. tag $TAG"
