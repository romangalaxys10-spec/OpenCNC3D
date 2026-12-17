# Install OpenCNC3D on macOS — step by step

Target: Apple Silicon Mac, macOS 14+, OpenCNC3D Dawn3D v0.9.18.

## Fast path

```sh
git clone https://gitlab.com/ryzen.advanced/opencnc3d-macos-companion.git
cd opencnc3d-macos-companion
./install.sh
~/Applications/OpenCNC3D/PLAY-METALFX.command
```

That is the whole install. `install.sh` fetches the official package from
the publisher, checks SHA-256, and wires MetalFX + TAA + Retina.

## What “complete” means (and what we refuse to host)

A complete player install needs:

| Piece | Where it comes from | In this repo? |
|---|---|---|
| Official Dawn3D zip (engine + baked packs + `CONQUER.MIX`) | opencnc3d.com | No — downloader only |
| Movies + music | archive.org via official launcher | No |
| MetalFX companion | this repo | Yes |
| FX preset | this repo | Yes |
| Last public engine source (v0.9.12) | branch `upstream-0.9.12` | Yes (GPL) |
| N64 cartridge dump | you | Never |
| EA Red Alert / extra MIX | you / official launcher | Never |

The official **player zip already contains** the baked N64 packs and
`CONQUER.MIX`. That is why `install.sh` exists: a fresh Mac gets the same
complete game the publisher serves, without this repo becoming a pirate
mirror.

## Manual path (no git)

1. `https://www.opencnc3d.com/releases/latest`
2. Download `OpenCNC3D-macos-v0.9.18.zip` parts (or Complete `.pkg`).
3. Concatenate the parts, check `shasum -a 256`, extract, open `OpenCNC3D.app`.
4. In the launcher tick Movies and Music.
5. Apply `presets/fx-keys.txt`.
6. Build MetalFX:

   ```sh
   cd metalfx-companion && ./build.sh
   ```

## First launch checklist

- [ ] `OpenCNC3D.app` opens the launcher (not a “damaged” dialog)
- [ ] Launcher → Dawn3D → Play
- [ ] Movies/music download completes (`opencnc3d-media-td.txt` says `complete`)
- [ ] Screen Recording granted to MetalFX Screen Upscaler
- [ ] `PLAY-METALFX.command` shows both processes
- [ ] Game log: `DISPLAY|hidpi|wanted=1|applied=1`

## Uninstall

Quit the game and the launcher, then delete these in Finder
(Go → Home → Applications):

- `Applications/OpenCNC3D`
- `Applications/MetalFX Screen Upscaler.app`
- `Application Support/OpenCNC3D` (Library)

The installer never deletes saves.
