# Run tests

Use `mulle-sde test` or `mulle-test test` to run the tests. Each test is
specified by a file with file extensions `.m` or `.aam`. This file
is compiled and linked with **MulleCGCairo-test**.

* rebuild the main project with `mulle-sde test craft`
* run specific test with `mulle-sde test run <testfile>`
* rerun tests with `mulle-sde test rerun`

Extension    | Description
-------------|-------------------------
`.m`, `.aam` | Test source
`.stdin`     | Command standard input
`.stdout`    | Expected command standard output


There are quite a few more options to tweak each test. 
See [mulle-test](//github.com/mulle-sde/mulle-test) for more info.


## Test Organization

- `10-first/` - Basic tests (noleak, TAO)
- `20-cairo-hello/` - Cairo "hello world" sanity test
- `25-clip/` - path clipping: the preserved path, scissor interplay,
  save/restore and `resetClip`
- `50-framebuffer/` - the generic framebuffer contract: clear (with a stale
  scissor) and screenshot, reached through the CGContext API only
- `60-layer/` - the same contract on a real `CGGraphicsLayer`: render through
  the layer pipeline, clear with the scissor that layer left behind, and a
  screenshot the size of the layer canvas
- `70-layer-offset/` - layer geometry: a canvas whose origin is not 0,0 and a
  layer whose frame is not at the framebuffer origin, each drawn and then
  screenshotted. Catches consumers that read `(0,0,canvas.size)` instead of
  following the layer frame


## Dependencies

### System Dependencies Required

⚠️ **IMPORTANT**: The tests require Cairo to be installed on the system:

**Debian/Ubuntu:**
```bash
sudo apt install libcairo2-dev pkg-config
```

**macOS:**
```bash
brew install cairo pkg-config
```

**Windows (vcpkg):**
```bash
vcpkg install cairo
```

### Verifying Cairo Installation

```bash
pkg-config --cflags --libs cairo
```

Should output something like:
```
-I/usr/include/cairo -I/usr/include/pixman-1 ... -lcairo
```


## Test-Driven Development

We follow TDD principles:

1. **Write the test first** - Define expected behavior
2. **Watch it fail** - Verify the test detects the missing feature
3. **Implement the feature** - Make the test pass
4. **Refactor** - Clean up while keeping tests green


## Current Test Status

### 20-cairo-hello/simple.m

**Status:** ✅ PASSING

**Purpose:** Verifies basic project infrastructure:
- MulleCGCairo library builds correctly
- Library is linkable from tests
- Basic Objective-C runtime works

### 20-cairo-hello/hello.m

**Status:** ✅ PASSING (placeholder)

**Purpose:** Will test MulleCGCairo's CGContext API (not Cairo directly!)

**Current:** Just a placeholder that prints TODO message

**Future:** Once we implement CGFunctionTable+cairo, this will:
1. Create a CGContext with Cairo backend
2. Draw shapes using CGContext API
3. Verify the drawing worked

**Key insight:** Tests should use MulleCGCairo's API (`#import <MulleCGCairo/MulleCGCairo.h>`), 
NOT include `<cairo.h>` directly. Cairo is an implementation detail hidden inside MulleCGCairo.


## Demo: rotating triangle (30 PNGs)

`40-demo/rotate-triangle.m` draws a Gouraud-shaded triangle over one full
revolution in 30 frames. Transforms/path go through the Cairo function table;
the fill uses a Cairo mesh pattern with one color per corner, which is the
Cairo equivalent of OpenGL per-vertex Gouraud interpolation. It writes
`frames/triangle-00.png` ... `frames/triangle-29.png`.

```sh
mulle-sde test run test/40-demo/rotate-triangle.m
```

The triangle is intentionally isosceles (not equilateral), so all 30 frames
have distinct orientations. Each frame is 160×160 RGB.

## Demo: four-color texture triangle (30 PNGs)

`40-demo/texture-triangle.m` builds a 4×4 `CGFramebuffer` with red/green/blue/
yellow corners, registers it as a texture via `framebufferTextureID`, and maps
it onto the rotating triangle with `setFillImagePattern` (bilinear filtering).
This is the classic nanovg/OpenGL "Gouraud bitmap" approach.

```sh
mulle-sde test run test/40-demo/texture-triangle.m
```

Writes `frames/texture-00.png` ... `frames/texture-29.png`; all 30 frames are
distinct.
