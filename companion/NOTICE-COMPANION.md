# Notices

## What this repository is

A macOS companion for [OpenCNC3D](https://github.com/freschism3000/OpenCNC3D):
installer, MetalFX Screen Upscaler, FX preset, launcher.

This is **not** a fork of the OpenCNC3D engine source. The newest public engine
source is v0.9.12. The player build installed by `install.sh` is official
**v0.9.18** from `opencnc3d.com`. We do not modify engine files.

## Upstream

- Project: https://github.com/freschism3000/OpenCNC3D
- Site: https://www.opencnc3d.com
- License: GNU GPL-3.0
- Tiberian Dawn logic: Copyright 2020 Electronic Arts Inc., GPL-3.0 with
  additional GPL §7 terms (Vanilla Conquer, commit `ce83b59e…`).
- N64 3D assets: extracted from the European C&C cartridge by the upstream
  tools. Those assets are not in this repository.

## What we do not host

- `CONQUER.MIX`, `SOUNDS.MIX`, `SPEECH.MIX`, `SCORES.MIX`, any `.MIX`
- Any `.pack` baked from the N64 ROM or the 1995 DOS discs
- Any `.VQA` movie or `.AUD` music
- The 2.18 GB official zip or its parts
- Nintendo or EA trademarks, artwork, or firmware

`install.sh` downloads the official package from the publisher and verifies the
publisher's SHA-256 manifest. That is a download, not a rehost.

## Trademarks

Command & Conquer, Tiberian Dawn, Red Alert, Westwood, EA, Nintendo 64 and
Nintendo are trademarks of their respective owners. This companion is unofficial.

## MetalFX

MetalFX is Apple's framework, used via the system SDK on Apple Silicon.
This companion is not an Apple product.

## Quarantine / Gatekeeper

The official OpenCNC3D macOS packages are not signed with a Developer ID and
are not notarized. Apple's Gatekeeper will offer “Move to Trash” on a
browser-downloaded copy. `install.sh` may remove the `com.apple.quarantine`
xattr **after** the official SHA-256 matches, which is the same step
opencnc3d.com's own Mac README tells players to run
(`xattr -d com.apple.quarantine ~/Downloads/OpenCNC3DInstaller-….pkg`).
We do not disable SIP, AMFI, or any other macOS security control.
