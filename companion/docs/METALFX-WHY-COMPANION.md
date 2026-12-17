# Why MetalFX is a companion process, not an in-game toggle

OpenCNC3D’s renderer is SDL2 + OpenGL 1.x fixed-function
(`game/cnc_eyes.cpp` upstream). On Apple Silicon, macOS translates that GL
to Metal internally. The game never sees a `MTLDevice`, never creates a
`CAMetalLayer`, never encodes a `MTLCommandBuffer`.

`MetalFX.framework` is Metal-only:

```
MTLFXSpatialScalerDescriptor.supportsDevice(MTLDevice)
descriptor.makeSpatialScaler(device:)
scaler.colorTexture   // MTLTexture
scaler.encode(commandBuffer:)
```

There is no public API to hand MetalFX an `SDL_GLContext`, a `CGLContext`,
or a window ID and have it hook the present. Wine/CrossOver MetalFX hacks
target DirectX-on-Metal (GPTK), which this game is not.

## What we tried first

| Ask | Result |
|---|---|
| Enable MetalFX “into the game” | Impossible without a Metal renderer rewrite |
| intel/tsnc | Windows/DirectX texture compression SDK. `dxc.exe` is LFS PE. cmake dies. |
| gtrg55/dlss5-macos-overlay | Screen-capture overlay, ~6 FPS, needs `nvngx_dlssnr.dll`. Not DLSS. |
| Existing `/Users/d/Proto/MetalFXUpscaler` | Spatial capture upscaler already on disk — extended it |

## What ships

`metalfx-companion/` — Swift app:

- `SCContentFilter(desktopIndependentWindow:)` on the OpenCNC3D window
- `CVMetalTextureCache` → `MTLTexture` (bgra8Unorm)
- `MTLFXSpatialScalerDescriptor`, `.perceptual`, 2x/3x/4x
- `--auto` ranks windows whose title contains OpenCNC3D / Command & Conquer
  and starts capture after one second

## What we did not ship

Frame generation (`MTLFXFrameInterpolator`) needs motion vectors.
Screen capture has none. Interpolating a 1995 RTS from captured frames
smears moving units and adds a display-lag frame. Off.

If upstream ever writes a Metal renderer, this companion becomes a
one-file in-process scaler. Until then, companion is the honest answer.

## Screen Recording

macOS 14+ requires TCC for window capture. First launch:

1. System Settings → Privacy & Security → Screen Recording
2. Enable **MetalFX Screen Upscaler**
3. Quit the app, rerun `PLAY-METALFX.command`

We do not and will not bypass TCC.
