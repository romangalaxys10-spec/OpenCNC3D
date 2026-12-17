---
title: OpenCNC3D — Command & Conquer N64 on macOS, MetalFX companion fork
description: >-
  Fork of freschism3000/OpenCNC3D. Play the Nintendo 64 presentation of Command &
  Conquer on Apple Silicon with Apple MetalFX, TAA and full Retina. SHA-256
  verified installer for the official v0.9.18 player build. Engine source (last
  public GPL snapshot v0.9.12) is in this repo. Not a game-data rehost.
---

# OpenCNC3D (macOS companion fork)

**This is a fork of [freschism3000/OpenCNC3D](https://github.com/freschism3000/OpenCNC3D)**
— the Nintendo 64 presentation of Command & Conquer, rebuilt for PC.

This fork keeps the **entire public engine source** (`game/`, `brain/`, `app/`,
`launcher/`, `tools/`, `sidebar/`, `menu/`, `video/` — last public snapshot
**v0.9.12**, GPL-3.0) and adds a **macOS / Apple Silicon companion layer** the
upstream player build does not ship:

- Apple **MetalFX** spatial upscaler (`MTLFXSpatialScaler`, perceptual, 2x/3x/4x)
- Enforced **TAA + Retina** preset (including the `hidpi 1 # was 0` loader trap)
- `install.sh` — SHA-256 verified downloader for the official **v0.9.18** player package
- `PLAY-METALFX.command` — one command starts game + upscaler

> **Not a game-data rehost.** EA `.MIX` archives, N64 ROM dumps, `.VQA` movies
> and baked `.pack` files are **not in this repository**. The installer pulls
> the official player zip from `opencnc3d.com` and checks the publisher manifest.

[![GitHub last commit](https://img.shields.io/github/last-commit/romangalaxys10-spec/OpenCNC3D)](https://github.com/romangalaxys10-spec/OpenCNC3D)
[![Fork of freschism3000](https://img.shields.io/badge/fork%20of-freschism3000%2FOpenCNC3D-blue)](https://github.com/freschism3000/OpenCNC3D)
[![License engine: GPL-3.0](https://img.shields.io/badge/engine-GPL--3.0-blue)](LICENSE)
[![License companion: MIT](https://img.shields.io/badge/companion-MIT-green)](companion/LICENSE-COMPANION)
[![Platform](https://img.shields.io/badge/macOS-14%2B%20Apple%20Silicon-black)](companion/docs/INSTALL-MACOS.md)
[![MetalFX](https://img.shields.io/badge/MetalFX-Spatial%20Scaler-1d6ff2)](companion/docs/METALFX-WHY-COMPANION.md)
[![GitLab mirror](https://img.shields.io/badge/GitLab-ryzen.advanced%2Fopencnc3d--macos--companion-orange)](https://gitlab.com/ryzen.advanced/opencnc3d-macos-companion)

---

## Install on another Mac (one line, no clone)

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/romangalaxys10-spec/OpenCNC3D/main/companion/bootstrap.sh)"
```

Or clone the fork:

```sh
git clone https://github.com/romangalaxys10-spec/OpenCNC3D.git
cd OpenCNC3D
./companion/install.sh
~/Applications/OpenCNC3D/PLAY-METALFX.command
```

`install.sh` does not use the v0.9.12 source in this repo to build the game
(the newest player build is v0.9.18, and its source is private upstream —
see [UPSTREAM-README.md](UPSTREAM-README.md) and `BUILDING.md`). It downloads
the official v0.9.18 macOS package from the publisher, verifies SHA-256, and
wires MetalFX + TAA + Retina.

First MetalFX start: **System Settings → Privacy & Security → Screen Recording**
→ enable **MetalFX Screen Upscaler**, then rerun `PLAY-METALFX.command`.

---

## Original repo vs this fork

Upstream README (engine, building from source, RE notes):
[UPSTREAM-README.md](UPSTREAM-README.md) · [BUILDING.md](BUILDING.md)

| Area | Upstream [freschism3000/OpenCNC3D](https://github.com/freschism3000/OpenCNC3D) | This fork |
|---|---|---|
| **Relationship** | Original project | GitHub fork + macOS companion |
| **Engine source** | Snapshot **v0.9.12** (each release replaces the repo; no history) | Same snapshot, **kept in this fork** |
| **Player build** | **v0.9.18** (2026-12-15), source private | `companion/install.sh` installs that official package, unmodified |
| **License** | GPL-3.0 (renderer + EA’s 2020 Tiberian Dawn logic) | Engine stays GPL-3.0. Companion is **MIT** ([LICENSE-COMPANION](companion/LICENSE-COMPANION)) |
| **Game data** | Never in the source repo. Player zips carry baked packs + `CONQUER.MIX`. | **Never hosted here.** Verified downloader only. |
| **macOS install** | Unsigned `.pkg` / 3-part 2.18 GB zip | `companion/install.sh` — API discovery, join parts, SHA-256, overlay into `~/Applications/OpenCNC3D` |
| **MetalFX** | None. Renderer is SDL2 + OpenGL 1.x. | **Companion process** (`MTLFXSpatialScaler`), `--auto` window lock |
| **Frame generation** | None | **Off.** Captured-frame interpolation smears an RTS. Documented. |
| **TAA / Retina** | TAA in Visuals; unmarked `hidpi 1` is forced back to `0` | Preset pins TAA `0.90 / 0.35 / 0.85` and `hidpi 1 # was 0` |
| **Launcher** | `OpenCNC3D.app` | `PLAY-METALFX.command` |
| **intel/tsnc** | not used | Evaluated: Windows/DirectX, `dxc.exe` is a PE. **Cannot build on macOS.** |
| **DLSS5 overlay** | not used | Evaluated: not NVIDIA DLSS, ~6 FPS, needs a DLL. **Skipped.** |
| **RA3D** | Separate module | Not default; official launcher Add Game |
| **GitLab** | — | Mirror / landing: [ryzen.advanced/opencnc3d-macos-companion](https://gitlab.com/ryzen.advanced/opencnc3d-macos-companion) |

### What this fork actually adds

Everything under [`companion/`](companion/) is new. Nothing in `game/`, `brain/`,
`app/`, `launcher/` was modified. If upstream later writes a Metal renderer,
the companion becomes optional.

```
companion/
├── install.sh              official downloader + preset + MetalFX build
├── scripts/                PLAY-METALFX, FX applier
├── presets/                TAA + Retina keys
├── metalfx-companion/      Swift MetalFX + ScreenCaptureKit app
├── docs/                   why companion, TSNC/DLSS, install, comparison
├── LICENSE-COMPANION       MIT
└── NOTICE-COMPANION.md     what we do and do not host
```

---

## Why MetalFX is a companion, not an in-game toggle

```
OpenCNC3D  →  SDL2  →  OpenGL 1.x  →  Apple GL-on-Metal  →  display
MetalFX    →  Metal only. No MTLDevice, no CAMetalLayer, no MTLTexture in the game.
```

The companion captures the game window with ScreenCaptureKit and upscales it
with Apple’s `MTLFXSpatialScaler`. Full write-up:
[`companion/docs/METALFX-WHY-COMPANION.md`](companion/docs/METALFX-WHY-COMPANION.md).

![OpenCNC3D Enhanced title on M2 Max, Retina](companion/docs/img/title-hidpi.png)

---

## Requirements

| | |
|---|---|
| **Mac** | Apple Silicon (M1 / M2 / M3 / M4). Universal official binary; no Rosetta. |
| **macOS** | 14 (Sonoma)+. Tested on macOS 27.3, M2 Max. |
| **Disk** | ~5 GB |
| **Xcode CLT** | To build the MetalFX companion (`swiftc`) |
| **Screen Recording** | For MetalFX capture |

---

## Building the engine from this source

This snapshot is **v0.9.12**. A fresh clone compiles but will not run until you
supply your own EU N64 cartridge dump and 1995 MS-DOS discs — that is upstream’s
design, not something this fork changes. Read
[BUILDING.md](BUILDING.md) and [UPSTREAM-README.md](UPSTREAM-README.md).

For playing the current **v0.9.18** game, use `companion/install.sh`. That is
the path this fork actually supports on a player Mac.

---

## What this fork is not

- Not a mirror of EA / Nintendo art, music, video or ROM
- Not NVIDIA DLSS, FSR, XeSS, or Intel TSNC
- Not affiliated with EA, Nintendo, Westwood, or the upstream authors
- Not a rewrite of the C++ renderer

---

## FAQ

**Is this the full game?**  
The official Complete package includes Dawn3D offline. This installer fetches
that package from the publisher. We do not host the 2.18 GB zip.

**Does MetalFX work inside the game window?**  
No. It runs beside the game. That is the only way to use MetalFX on an OpenGL
app today.

**Will you add frame generation?**  
No. If upstream ever writes a Metal renderer, `MTLFXFrameInterpolator` becomes
possible in-process.

**Why is the source v0.9.12 when the player build is v0.9.18?**  
Upstream made newer source private. This fork cannot publish what upstream
withheld. The installer gets you the current player build.

**Windows?**  
Official Windows packages exist at opencnc3d.com. The companion is macOS only.

---

## Credits

- **OpenCNC3D** — [freschism3000](https://github.com/freschism3000/OpenCNC3D) ·
  [opencnc3d.com](https://www.opencnc3d.com) · Discord `discord.gg/HmwY4KVbpy`
- **Tiberian Dawn logic** — EA’s 2020 GPL release (Vanilla Conquer)
- **Command & Conquer** — Westwood / Electronic Arts
- **MetalFX** — Apple
- **This companion fork** — installed and wired on an M2 Max, macOS 27.3, Tbilisi

Engine: **GPL-3.0** (upstream [LICENSE](LICENSE)).  
Companion: **MIT** ([companion/LICENSE-COMPANION](companion/LICENSE-COMPANION)).  
Game artwork, audio and video remain the property of Electronic Arts and Nintendo.

---

[![Z.ai](https://img.shields.io/badge/Z.ai-R0K78RJKNW-6c47ff)](https://z.ai)
[![ZCode](https://img.shields.io/badge/ZCode-ALWM9JUA-0ea5e9)](https://zcode.ai)

<p align="center">
  <a href="https://github.com/romangalaxys10-spec/OpenCNC3D">GitHub fork</a> ·
  <a href="https://github.com/freschism3000/OpenCNC3D">Upstream</a> ·
  <a href="https://gitlab.com/ryzen.advanced/opencnc3d-macos-companion">GitLab</a> ·
  <a href="https://www.opencnc3d.com">opencnc3d.com</a>
</p>
