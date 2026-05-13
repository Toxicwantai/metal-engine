# metal-engine

A small C++ / Objective-C++ 3D engine on Apple Metal. GLFW window, Phong-lit
demo scene, FPS-style camera. macOS only.

## Features

- Pure Objective-C Metal API (no Metal-cpp dependency)
- Offline shader compilation: `.metal` → `.air` → `.metallib` via CMake
- Vertex + Phong fragment shader with procedural checker pattern and distance
  attenuation
- FPS camera with `simd_float4x4` view / right-handed perspective matrices
- Mesh primitives: cube, subdivided plane, UV sphere
- Depth-tested, back-face-culled, sRGB framebuffer

## Requirements

- macOS (developed on macOS 26 Tahoe, Apple Silicon)
- Xcode command line tools
- Homebrew packages: `cmake`, `glfw`

```sh
brew install cmake glfw
```

### macOS 26 (Tahoe) only

Xcode 26 ships the Metal compiler as a separate downloadable component.
If `cmake --build` fails with `cannot execute tool 'metal'`, run:

```sh
xcodebuild -downloadComponent MetalToolchain
```

One-time ~688 MB download.

## Build

```sh
git clone https://github.com/Toxicwantai/metal-engine.git
cd metal-engine
mkdir -p build && cd build
cmake .. -DCMAKE_PREFIX_PATH=$(brew --prefix glfw)
cmake --build . -j 8
./metal_engine
```

## Controls

| Key            | Action                          |
| -------------- | ------------------------------- |
| `W A S D`      | Move (camera-relative)          |
| `Space` / `Q`  | Up / Down                       |
| `Shift`        | Boost                           |
| Mouse          | Look (cursor captured)          |
| `Tab`          | Toggle cursor capture           |
| `Esc`          | Quit                            |

## Project layout

```
CMakeLists.txt           build + Metal shader pipeline
src/
  main.mm                GLFW window, Cocoa→CAMetalLayer bridge, scene, loop
  Renderer.{h,mm}        MTLDevice / queue / pipeline / depth, frame encoding
  Camera.{h,cpp}         FPS camera + simd matrix helpers (mat:: namespace)
  Mesh.{h,cpp}           cube / plane / sphere builders
  ShaderTypes.h          structs shared between C++ and MSL
shaders/
  Shaders.metal          vertex + Phong fragment
```

## Demo scene

Ground plane, three rotating colored cubes, tall pillar, sphere, and an
orbiting warm light visualized as a small bright sphere.
