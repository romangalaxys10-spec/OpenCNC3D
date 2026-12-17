# Upstream vs this companion

Short link to this file: “original repo vs our fork”.

## What upstream is

| | |
|---|---|
| Project | [OpenCNC3D](https://github.com/freschism3000/OpenCNC3D) |
| What it is | N64 presentation of Command & Conquer: Tiberian Dawn, rebuilt for PC |
| Player version | **v0.9.18** (2026-12-15) from [opencnc3d.com](https://www.opencnc3d.com) |
| Public source | **v0.9.12** (2026-11-23). Newer source is private. |
| License | GPL-3.0. EA’s 2020 Tiberian Dawn logic is inside, GPL-3.0, modified. |
| Game data | Not in the source repo. Player zips carry baked packs + `CONQUER.MIX`. |
| Platforms | macOS 14+ (universal), 64-bit Windows 10/11 |

The official README says each release *replaces* the repository wholesale.
There is no git history. A new release does not build on the previous one.

## How this companion was created

1. User asked to install `https://www.opencnc3d.com/` on the Mac.
2. GitHub Releases on `freschism3000/OpenCNC3D` were **empty**.
3. The launcher source (public v0.9.12) names the real feed:
   `GET /api/builds`, `GET /api/download?asset=<id>` (302 → signed GitHub asset).
4. We pulled v0.9.18 macOS in 3 parts (1 GiB + 1 GiB + 34 MB),
   joined them, and matched the publisher SHA-256
   `1072079b…fdce`.
5. SHA-verified zip extracted to `~/Applications/OpenCNC3D`.
6. Game booted: `GL_VERSION 2.1 Metal`, `GL_RENDERER Apple M2 Max`, Enhanced mode.
7. MetalFX / TSNC / DLSS5 were requested. OpenGL 1.x cannot take MetalFX
   injection. TSNC does not build on macOS. DLSS5 is not DLSS.
8. We shipped the thing that works: companion upscaler + TAA/Retina preset
   + verified downloader, as this repo.

We did **not** copy `game/`, `brain/`, `app/` or `launcher/` from upstream
into `main`. A **`upstream-0.9.12`** branch carries the last public engine
source, unmodified, so the GPL source is reachable from this project.

## Feature diff

| Feature | Official 0.9.18 | This companion |
|---|---|---|
| Dawn3D campaign / skirmish / N64 3D | yes | yes (official package) |
| RA3D | separate module | not default; launcher Add Game |
| Metal renderer | no | no |
| MetalFX in-process | impossible on GL | companion process, 2x/3x/4x |
| Frame gen | no | no (documented) |
| TAA | in Visuals | enforced + pinned |
| Retina `hidpi` | off by default; loader trap | on, marker kept |
| Unsigned pkg Gatekeeper | user does `xattr` by hand | installer strips quarantine after SHA match |
| Verified download | site / launcher | `install.sh` |
| TSNC | not used | evaluated, rejected |
| DLSS5 overlay | not used | evaluated, rejected |

## Legal

Companion = MIT. Engine = GPL-3.0 upstream. Game data = EA / Nintendo.
We do not relicense anything we do not own.
