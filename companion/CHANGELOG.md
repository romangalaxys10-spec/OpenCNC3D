# Changelog — OpenCNC3D macOS Companion

All notable changes to the **companion** (not the upstream engine).
Upstream engine changelog lives in the official package (`CHANGELOG.txt`)
and at [opencnc3d.com/releases](https://www.opencnc3d.com/releases).

## [1.0.0] — 2026-12-17

First public companion release. Installed and verified on
M2 Max, macOS 27.3, OpenCNC3D v0.9.18 Dawn3D Complete.

### Added
- `install.sh`: SHA-256 verified downloader for the official macOS package
  (`/api/builds` → `/api/download?asset=` → join parts → publisher manifest).
- MetalFX Screen Upscaler (`MTLFXSpatialScaler`, perceptual, 2x/3x/4x,
  ScreenCaptureKit, `--auto` window lock onto OpenCNC3D).
- `PLAY-METALFX.command`: one command starts game + upscaler.
- TAA + Retina FX preset, including the `hidpi 1 # was 0` loader marker.
- Docs: why MetalFX is a companion, TSNC/DLSS evaluation, upstream vs fork.

### Deliberately not added
- Frame generation (captured-frame interpolation smears an RTS).
- intel/tsnc (Windows/DirectX; `dxc.exe` is a PE; no macOS backend).
- gtrg55/dlss5-macos-overlay (not NVIDIA DLSS; ~6 FPS; needs a DLL).
- EA/Nintendo game data, the 2.18 GB official zip, or any `.MIX`/`.VQA`/ROM.

## [unreleased]
- Optional RA3D module installer (official launcher already supports Add Game).
- Homebrew tap for `glab`-style one-liner? Not planned; `install.sh` is enough.
