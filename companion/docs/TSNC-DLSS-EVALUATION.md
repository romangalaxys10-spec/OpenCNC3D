# TSNC and DLSS5 — evaluated, not shipped

Recorded so the next person does not rediscover this.

## intel/tsnc

- Repo: <https://github.com/intel/tsnc>
- What it actually is: **Texture Set Neural Compression SDK** (MIT)
- Not an upscaler, not frame gen, not MetalFX
- Build docs: Visual Studio 2022, Windows 11 SDK, CMake 4.0+, SM 6.10
- Top of `CMakeLists.txt`:

  ```cmake
  set(DXC_EXECUTABLE "${CMAKE_SOURCE_DIR}/external/dxc/bin/dxc.exe")
  if(NOT EXISTS "${DXC_EXECUTABLE}")
      message(FATAL_ERROR "DirectX Shader Compiler not found: ${DXC_EXECUTABLE}")
  endif()
  execute_process(COMMAND "${DXC_EXECUTABLE}" --version …)
  # must be 1.10.2611.19 (b6a4228f9)
  ```

- On this Mac: `dxc.exe` is a **Git LFS pointer** (ASCII), and the real
  blob is a Windows PE. `cmake -B build-mac` fails:

  ```
  CMake Error at CMakeLists.txt:37 (message):
    The checked-in DXC package must be version 1.10.2611.19 (b6a4228f9).
  ```

- No Apple Silicon / Metal backend in the tree.

Verdict: **cannot integrate**. Do not retry unless Intel ships Metal.

## gtrg55/dlss5-macos-overlay

- What the README claims: “DLSS 5 neural rendering overlay … for Apple Silicon”
- What it is: MLX image-enhancement of a **screen capture**, click-through overlay
- Not NVIDIA DLSS; no NVIDIA runtime on macOS
- Needs you to supply `nvngx_dlssnr.dll` as weight source
- ~6 FPS processing, adds latency, SDR only
- Requires macOS 26+, Screen Recording, unsigned homemade app
- Does not inject into games

Verdict: **skipped**. It would make OpenCNC3D look worse, not better.

## What we shipped instead

Apple MetalFX spatial scaler as a companion, plus in-game TAA + Retina.
See [METALFX-WHY-COMPANION.md](METALFX-WHY-COMPANION.md).
