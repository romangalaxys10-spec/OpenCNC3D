# MetalFX Screen Upscaler

Swift / AppKit / MetalFX / ScreenCaptureKit companion for OpenGL games
on Apple Silicon.

```sh
./build.sh
open build/"MetalFX Screen Upscaler.app" --args --auto
```

`--auto` ranks capturable windows, puts any window whose title contains
`OpenCNC3D` or `Command & Conquer` first, and starts capture after one second.

## Files

| File | Role |
|---|---|
| `Sources/MetalFXUpscaler.swift` | `MTLFXSpatialScaler` wrapper, geometry-cache |
| `Sources/ScreenCaptureManager.swift` | `SCStream` → `CVMetalTexture` |
| `Sources/MetalRenderView.swift` | `MTKView` presenting the scaled frame |
| `Sources/UpscalerWindowController.swift` | source picker, scale, auto-start |
| `Sources/AppDelegate.swift` | menu |
| `Sources/main.swift` | `NSApplication` |

MIT. Not an Apple product. Needs Screen Recording TCC.
