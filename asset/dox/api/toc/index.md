# MulleCGCairo Library Documentation for AI
<!-- Keywords: cairo, cgcontext, rendering, bitmap, headless, backend, png -->
## 1. Introduction & Purpose

MulleCGCairo is a **CPU (software) rendering backend for the MulleCG graphics
API**, implemented on top of the [Cairo](https://www.cairographics.org/)
2D graphics library. It plugs a Cairo-backed function-table into MulleCG's
`CGContext`, so existing MulleCG drawing code (`CGContextFill`, gradients,
text, images, layers, framebuffers) renders without a GPU, a window, or an
OS graphics context.

What it solves:

- **Headless rendering.** Draw with the normal `CGContext` API into an
  in-memory pixel buffer, then read the pixels back or write a PNG. Useful for
  servers, CI image tests, thumbnails, and golden-image comparison.
- **A portable fallback backend.** It is the CPU counterpart to
  `MulleCGNanovg` (GPU) and shares the same function-table contract, so code
  written against MulleCG can switch backends.

Key features at a high level:

- A concrete `CGCairoBitmapContext` class (a `CGContext` subclass) that owns a
  Cairo image surface backed by a `CGBitmap` in `CGBitmapEncodingNativeARGB32`.
- The Cairo implementations of MulleCG's three backend vtables
  (`CGCairoFunctionTable`, `CGCairoFontFunctionTable`,
  `CGCairoBackendFunctionTable`).
- PNG output via `CGBitmapWriteToPNGFile`, plus straight (unpremultiplied),
  top-down RGBA framebuffer readback.
- Cairo framebuffer objects for layer/FBO rendering.
- FreeType-backed fonts with per-glyph fallback and bundled faces
  (`sans`, `sans-bold`, `sans-italic`, `mono`, `symbols`, `symbols2`, `icons`,
  `emoji`).

A foundational part of the `MulleUI` family: it depends on `MulleCG` and is a
sibling of `MulleCGNanovg`.

## 2. Key Concepts & Design Philosophy

- **Backend via function tables.** MulleCG never calls Cairo directly. A
  `CGContext` holds a `_cgBackend.context` (here a `cairo_t *`) plus three
  vtables. This library supplies the Cairo fill-ins. `CGCairoBitmapContext`
  binds them in its `_bindTarget` method:
  `CGCairoFunctionTable`, `CGCairoBackendFunctionTable`, and (for fonts)
  `CGCairoFontFunctionTable`.

- **`CGCairoTarget` is the headless core.** A small C struct that owns a
  `CGBitmap`, a `cairo_surface_t` created *for* that bitmap's bytes (borrowed,
  not copied), and a `cairo_t`. The bitmap is the single source of pixels;
  Cairo writes directly into it.

- **ARGB32 == CGBitmapEncodingNativeARGB32.** Cairo's `CAIRO_FORMAT_ARGB32` is
  exactly MulleCG's premultiplied native-endian ARGB32, so no pixel conversion
  is needed on the draw path. Conversion (unpremultiply, channel reorder)
  happens only when reading back straight RGBA or writing PNG.

- **CPU-only, no window.** The context reports
  `_backend = UIGraphicsBackendTerminal`. There is no GL, Wayland, or
  presentation dependency. `-activeThread` returns `[NSThread currentThread]`,
  so a headless context is bound to its creating thread.

- **State is split between Cairo and the backend.** Paint/alpha/font state that
  Cairo's own gstate does not track is kept in a per-`cairo_t` user-data
  `mulle_cairo_state`. `save`/`restore` snapshot both, so a script's
  `fillStyle` cannot leak across a restore.

- **Frame management is emulated.** `beginFrame` pushes a save and clips to the
  window; `endFrame`/`cancelFrame` pop it. There is no real GPU frame concept.

- **Process-wide font registry.** Fonts are Cairo font faces, independent of a
  surface, and are kept in one static registry so a `CGLayoutContext` can
  create/measure a font without a drawing context.

## 3. Core API & Data Structures

The public API is exported through the umbrella header
`#import <MulleCGCairo/MulleCGCairo.h>` (which includes the generated
`_MulleCGCairo-export.h`). All signatures below are copied verbatim from the
public headers.

### 3.1. `CGCairoContext.h`

#### `@interface CGCairoContext : CGContext`
The common abstract base for Cairo-backed `CGContext` subclasses. It overrides
the "future" backend defaults that are irrelevant for a CPU rasterizer:

- `+ (BOOL) supportsAntiAliasing` — returns `NO`.
- `- (void) setViewport:(CGPixelRect) rect` / `- (CGPixelRect) viewport`.
- `- (void) suspendRender`, `- (void) flushRender`, `- (void) resumeRender` —
  no-ops.
- `- (void) changeRender:(struct CGFrameInfo *) info` — records the frame info.
- `- (void *) gpuTextureForImageID:(NSInteger) textureID` — returns `NULL`.
- `- (struct CGBitmap) readFramebufferBitmap:(CGPixelRect) rect framebufferBitmapType:(CGFramebufferBitmapType) type allocator:(struct mulle_allocator *) allocator` — base returns `CGBitmapNull` (overridden by the concrete class).
- `- (struct CGBitmap) RGBABytesBitmapOfImage:(CGImage *) image allocator:(struct mulle_allocator *) allocator` — base returns `CGBitmapNull`.
- `- (void) clearFramebufferBits:(NSUInteger) bits color:(CGColor) color` — base no-op.
- `- (NSUInteger) framebufferBitsWithColorBit:(BOOL) flag`.
- `- (void) bindGPUFramebuffer:(void *) framebuffer`, `- (void) bindDefaultGPUFramebuffer`, `- (void) bindImage:(CGImage *) image toTextureUnit:(NSUInteger) index` — no-ops.
- `- (void) barrier`, `- (struct CGBitmap) framebufferBitmap` — no-op / `CGBitmapNull`.
- `- (CGPixelSize) bitmapSizeOfFramebuffer:(struct CGContextFramebuffer) fb` — resolves the size for layer framebuffers.

### 3.2. `CGCairoBitmapContext.h`

#### `@interface CGCairoBitmapContext : CGCairoContext`
The only concrete context. It owns a `struct CGCairoTarget` (`_target`) and the
current `CGPixelSize` (`_targetSize`).

**Lifecycle / factory:**

```objc
+ (instancetype) contextWithPixelSize:(CGPixelSize) size;
+ (instancetype) contextWithPixelSize:(CGPixelSize) size
                       nameUTF8String:(char *) nameUTF8String;

- (instancetype) initWithPixelSize:(CGPixelSize) size;
- (instancetype) initWithPixelSize:(CGPixelSize) size
                    nameUTF8String:(char *) nameUTF8String;
```

The `+` factories allocate, initialize, and `autorelease`. A size with a width
or height below `1` makes initialization fail (returns `nil`).

**Inspection:**

```objc
- (CGPixelSize) pixelSize;
- (struct CGBitmap) bitmap;
- (cairo_t *) cairoContext;
```

`-bitmap` returns the *borrowed* target bitmap (do not free it; it lives as
long as the context). `-cairoContext` exposes the raw `cairo_t *` for direct
Cairo calls.

**Resize:**

```objc
- (BOOL) resizeToPixelSize:(CGPixelSize) size;
```

Recreates the Cairo surface and bitmap. Returns `NO` while rendering
(`_isRendering`) or if the new surface cannot be created; on failure the
previous surface is left untouched. Resizing to the current size is a no-op
that returns `YES`.

**PNG output:**

```objc
- (BOOL) writePNGUTF8String:(char *) path;
```

Flushes and writes the target through `CGBitmapWriteToPNGFile`. Returns `YES`
on success.

**Framebuffer contract (backend half of `CGContext(CGFramebuffer)`):**

```objc
- (void) clearFramebufferBits:(NSUInteger) bits color:(CGColor) color;
- (struct CGBitmap) framebufferBitmap;
- (struct CGBitmap) readFramebufferBitmap:(CGPixelRect) rect
                    framebufferBitmapType:(CGFramebufferBitmapType) fType
                                allocator:(struct mulle_allocator *) allocator;
```

- `-clearFramebufferBits:color:` — Cairo has one color buffer and no depth or
  stencil, so `bits` is ignored: the whole surface is painted with `color`
  using the source operator and a reset clip (the previous frame is replaced;
  a leftover transform/clip cannot move or shrink the wipe).
- `-framebufferBitmap` — a full-canvas screenshot: straight (unpremultiplied),
  top-down RGBA in a freshly allocated bitmap the caller owns and frees with
  `CGBitmapDone`.
- `-readFramebufferBitmap:framebufferBitmapType:allocator:` — a clipped crop of
  the canvas as straight RGBA. Only `CGFramebufferRGBABytes` is supported;
  a rect entirely outside the canvas, or any other bitmap type, returns
  `CGBitmapNull`.

Also note the header forward-declares `typedef struct _cairo cairo_t;` so
`cairo.h` is not pulled in publicly.

### 3.3. `CGCairoTarget.h`

#### `struct CGCairoTarget`

```c
struct CGCairoTarget
{
   struct CGBitmap        bitmap;
   cairo_surface_t       *surface;
   cairo_t               *context;
};
```

The headless side of the backend: it owns pixels but knows nothing about
windows, GL, Wayland, or presentation. The `bitmap` is in
`CGBitmapEncodingNativeARGB32`.

**Functions** (all exported via `MULLE_CG_CAIRO_GLOBAL`):

```c
int   CGCairoTargetInit( struct CGCairoTarget *target,
                         struct CGPixelSize size,
                         struct mulle_allocator *allocator);
```
Allocates the bitmap bytes and creates a Cairo surface/context over them.
Returns `0` on success, non-zero on failure. `allocator` may be `NULL`
(`mulle_default_allocator` is used).

```c
void  CGCairoTargetDone( struct CGCairoTarget *target);
```
Destroys the Cairo context and surface, then the bitmap. NULL-safe.

```c
void  CGCairoTargetFlush( struct CGCairoTarget *target);
```
Flushes the Cairo surface (`cairo_surface_flush`).

```c
int   CGCairoTargetWritePNGFile( struct CGCairoTarget *target,
                                 char *filename);
```
Flushes and writes the target through `CGBitmapWriteToPNGFile`, exercising the
encoding-aware unpremultiply/channel-order conversion. Returns `0` on success,
`-1` on failure.

```c
struct CGBitmap
   CGCairoTargetReadFramebufferBitmap( struct CGCairoTarget *target,
                                       struct CGPixelSize targetSize,
                                       CGPixelRect rect,
                                       CGFramebufferBitmapType type,
                                       struct mulle_allocator *allocator);
```
Reads a clipped rectangle as straight, top-down RGBA. The returned bitmap
belongs to the caller (free with `CGBitmapDone`). Non-`CGFramebufferRGBABytes`
types, or a rect entirely outside the target, return `CGBitmapNull`.

**Static inline helpers:**

```c
static inline int   CGCairoTargetIsNull( struct CGCairoTarget *target);
static inline struct CGBitmap CGCairoTargetGetBitmap( struct CGCairoTarget *target);
static inline cairo_t *CGCairoTargetGetCairoContext( struct CGCairoTarget *target);
```

`CGCairoTargetIsNull` is true when `target` is `NULL`, has no `context`, or
holds a null bitmap.

### 3.4. `CGFunctionTable+cairo.h`

The Cairo vtables, as `MULLE_CG_CAIRO_GLOBAL` globals:

```c
MULLE_CG_CAIRO_GLOBAL
CGFunctionTable         CGCairoFunctionTable;

MULLE_CG_CAIRO_GLOBAL
CGFontFunctionTable     CGCairoFontFunctionTable;

MULLE_CG_CAIRO_GLOBAL
CGBackendFunctionTable  CGCairoBackendFunctionTable;
```

- `CGCairoFunctionTable` — the render vtable (state, frames, composites,
  transforms, images, paths, shapes, scissor/clip, style, gradients, trace).
  `.copyPath` and `.precompilePath` are left `NULL` (path precompilation is a
  NanoVG concept).
- `CGCairoFontFunctionTable` — the font/text vtable (fonts, fallbacks, text
  style, text draw/measure, line breaking, metrics). `.attributedText` is not
  implemented and stays `NULL`. `.createFontAtIndex` /
  `.createFontMemAtIndex` are also not set.
- `CGCairoBackendFunctionTable` — framebuffer lifecycle
  (`createFramebuffer`, `deleteFramebuffer`, `bindFramebuffer`,
  `bindDrawFramebuffer`, `framebufferTextureID`).

The exact `CGFunctionTable`, `CGFontFunctionTable`, and
`CGBackendFunctionTable` field layouts live in MulleCG
(`<MulleCG/CGFunctionTable.h>`, `<MulleCG/CGFontFunctionTable.h>`,
`<MulleCG/CGBackendFunctionTable.h>`). The function-table functions take a
`void *` context; passing a `cairo_t *` is the intended usage.

### 3.5. `CGContext+cairo.h`

Two categories, with **no methods declared in the public header**:

```objc
@interface CGContext( cairo)
@end

@interface CGContext( cairoTexture)
@end
```

Their implementations hook the Cairo backend into MulleCG's `CGContext`:

- `CGContext( cairo)` installs the Cairo backend when MulleCG initializes a
  context without an OS graphics context (creates a `1x1` image surface
  placeholder, sets the three vtables), and implements `reset` and the backend
  teardown. Only the CPU image backend is implemented; other
  `MULLE_CG_CAIRO_BACKEND_*` kinds are compile errors.
- `CGContext( cairoTexture)` implements MulleCG's texture/image protocol by
  mapping texture IDs to Cairo surfaces (create from RGBA bytes, from file, or
  from memory; update, query size, delete). GPU-specific entry points
  (`textureIDWithGPUTexture:`, `gpuTextureForTextureID:`) return
  invalid/NULL because there is no GPU.

Treat these as internal integration points: use `CGCairoBitmapContext` and the
function tables rather than calling these directly.

### 3.6. `MulleObjCDeps+MulleCGCairo.h`

```objc
@interface MulleObjCDeps( MulleCGCairo)
+ (struct _mulle_objc_dependency *) dependencies;
@end
```

Declares this library's load-time dependency set for the mulle-objc runtime.
Public only so dependent libraries can reference it.

### 3.7. `_MulleCGBackend.h` (private)

Not in the public export list. Defines the compile-time backend selector
(`MULLE_CG_CAIRO_BACKEND_IMAGE` default, plus XLIB/QUARTZ/WIN32/GL kinds) and
`MULLE_CG_CAIRO_BACKEND_KIND`. Only the IMAGE kind is implemented.

## 4. Performance Characteristics

- **Pure CPU rasterization.** All drawing is Cairo software rendering into an
  in-memory image surface. Throughput is bounded by Cairo's rasterizer and the
  CPU; there is no GPU acceleration.

- **Zero-copy draw path.** Cairo writes into the `CGBitmap` bytes in place.
  `CGCairoTargetInit` allocates the buffer once; a resize reallocates.

- **Readback is a crop.** `readFramebufferBitmap:...` converts ARGB32 to
  straight RGBA and returns a fresh allocation (O(pixels of the rect)). It is
  the only place pixel conversion happens, together with PNG export.
  `framebufferBitmap` reads the whole canvas.

- **Fonts.** Faces are resolved once and cached in a process-wide registry.
  Text is drawn in *runs*, switching faces per glyph where the current face
  lacks a glyph and a fallback is registered. Text measurement walks the same
  runs, so measured and drawn widths agree. Face lookup is a linear list scan
  (small N).

- **Images.** Loaded into per-context Cairo image surfaces held in a linked
  list; `imageSize` and `deleteImage` are list scans.

- **Not thread-safe.** A context is used from its creating thread only
  (`-activeThread` returns the current thread). The font registry is
  process-wide static state, so font creation should not be raced across
  threads. There is no internal locking.

- **State snapshots allocate.** Each `save` allocates a snapshot node and
  reference-counts clip paths; unbalanced `save`s are cleaned up at context
  destruction.

## 5. AI Usage Recommendations & Patterns

**Best practices:**

- Prefer `CGCairoBitmapContext` and the high-level `CGContext` API. Reach for
  `CGCairoTarget` + `CGCairoFunctionTable` only when you want Cairo-level
  control (custom mesh patterns, direct `cairo_*` calls).
- Use the factory `+contextWithPixelSize:` (or `...nameUTF8String:`) rather
  than `alloc`/`init`; they autorelease for you.
- Always pair `CGCairoTargetInit` with `CGCairoTargetDone`, and every
  readback bitmap with `CGBitmapDone`.
- Always `save`/`restore` around style/transform changes; the backend snapshots
  paint, alpha, and font state that Cairo's own gstate does not.
- Free any bitmap returned by `framebufferBitmap` or
  `readFramebufferBitmap:framebufferBitmapType:allocator:`.
- Pass `NULL` as the allocator to use `mulle_default_allocator`.

**Common pitfalls:**

- `-bitmap` and `-cairoContext` return borrowed pointers tied to the context's
  lifetime; do not free them.
- `-readFramebufferBitmap:...` only accepts `CGFramebufferRGBABytes`; any other
  type yields `CGBitmapNull` rather than converting.
- `-clearFramebufferBits:color:` ignores `bits` and always wipes the whole
  canvas.
- `resizeToPixelSize:` fails (returns `NO`) while a render is in progress and
  leaves the old surface in place.
- `+supportsAntiAliasing` is `NO` on the Cairo base, even though Cairo can
  anti-alias; do not rely on that flag to gate AA.
- A `1x1` placeholder surface exists during initialization; do not assume
  `-cairoContext` reflects the final size until initialization completes.
- Font data added with `createFontMem` must stay valid for the context's
  lifetime (unless `freeData` is `YES`).
- `attributedText` is unimplemented; use the plain text functions.

**Idiomatic usage:** create a `CGCairoBitmapContext`, draw with `CGContext*`
functions (or the `CGCairoFunctionTable` entries), then either
`writePNGUTF8String:` or read back a `CGBitmap`. Bundled font names
(`sans`, `mono`, `emoji`, ...) resolve without files on disk.

## 6. Integration Examples

### Example 1: Headless drawing and readback

```c
#import <MulleCGCairo/MulleCGCairo.h>
#import <MulleCG/CGContext+Drawing.h>

#include <stdio.h>

int   main( int argc, char *argv[])
{
   CGCairoBitmapContext   *context;
   struct CGBitmap         screenshot;
   float                   rgba[ 4 ];

   (void) argc;
   (void) argv;

   context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( 64, 64)];
   if( ! context)
      return( 1);

   // normal MulleCG drawing API, backed by Cairo
   CGContextFillColor( context, CGColorMake( 0.9, 0.2, 0.1, 1.0));
   CGContextBeginPath( context);
   CGContextRect( context, CGRectMake( 0.0, 0.0, 64.0, 64.0));
   CGContextFill( context);

   // full-canvas screenshot; the caller owns the bitmap
   screenshot = [context framebufferBitmap];
   if( CGBitmapIsNull( screenshot))
      return( 1);

   CGBitmapColorAverage1x1AtPoint( screenshot, 32.0, 32.0, rgba);
   printf( "center: %.2f %.2f %.2f %.2f\n", rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);

   CGBitmapDone( screenshot);
   return( 0);
}
```

### Example 2: Writing a PNG

```c
CGCairoBitmapContext   *context;

context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( 160, 160)
                                      nameUTF8String:"frame"];

CGContextFillColor( context, CGColorMake( 0.08, 0.09, 0.12, 1.0));
CGContextBeginPath( context);
CGContextRect( context, CGRectMake( 0.0, 0.0, 160.0, 160.0));
CGContextFill( context);

if( ![context writePNGUTF8String:"/tmp/frame.png"])
{
   fprintf( stderr, "could not write PNG\n");
   return( 1);
}
```

### Example 3: Driving the function table against a raw `CGCairoTarget`

```c
#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <cairo/cairo.h>

extern CGFunctionTable   CGCairoFunctionTable;

int   main( int argc, char *argv[])
{
   struct CGCairoTarget   target;
   cairo_t                *cr;

   (void) argc;
   (void) argv;

   if( CGCairoTargetInit( &target, CGPixelSizeMake( 128, 128), NULL))
   {
      fprintf( stderr, "could not create target\n");
      return( 1);
   }

   cr = CGCairoTargetGetCairoContext( &target);

   CGCairoFunctionTable.beginFrame( cr, CGSizeMake( 128.0, 128.0), 1.0);
   {
      CGCairoFunctionTable.fillColor( cr, CGColorMake( 0.2, 0.4, 0.8, 1.0));
      CGCairoFunctionTable.beginPath( cr);
      CGCairoFunctionTable.roundedRect( cr, CGRectMake( 16.0, 16.0, 96.0, 96.0), 12.0);
      CGCairoFunctionTable.fill( cr);
   }
   CGCairoFunctionTable.endFrame( cr);

   if( CGCairoTargetWritePNGFile( &target, "/tmp/shape.png"))
   {
      fprintf( stderr, "could not write PNG\n");
      CGCairoTargetDone( &target);
      return( 1);
   }

   CGCairoTargetDone( &target);
   return( 0);
}
```

### Example 4: Resizing and cropped readback

```c
CGCairoBitmapContext   *context;
struct CGBitmap         crop;
CGPixelRect             rect;

context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( 8, 8)];

// recreate the surface at a new size (fails while rendering)
if( ![context resizeToPixelSize:CGPixelSizeMake( 32, 32)])
{
   fprintf( stderr, "resize failed\n");
   return( 1);
}

rect.origin.x    = 4;
rect.origin.y    = 4;
rect.size.width  = 8;
rect.size.height = 8;

// only CGFramebufferRGBABytes is supported; returns straight RGBA
crop = [context readFramebufferBitmap:rect
                 framebufferBitmapType:CGFramebufferRGBABytes
                             allocator:NULL];
if( ! CGBitmapIsNull( crop))
{
   // use the crop...
   CGBitmapDone( crop);
}
```

## 7. Dependencies

Direct `mulle-sde` dependencies (from `.mulle/etc/sourcetree/config`):

- **MulleCG** — the CG abstraction layer (`CGContext`, `CGLayoutContext`,
  `CGBitmap`, `CGFunctionTable`, `CGFontFunctionTable`,
  `CGBackendFunctionTable`, `CGColor`, ...). This library implements its
  backend contract.
- **cairo** — the system Cairo 2D graphics library (`<cairo/cairo.h>`); used
  as a plain OS library (no build/cmake inheritance).
- **mulle-freetype** — FreeType font rendering support.
- **freetype** — the system FreeType library.
- **mulle-objc-tools** — mulle-objc build tooling.

Runtime (Objective-C) dependencies are declared through `MulleObjCDeps`
(`MulleObjC` and the MulleCG family).
