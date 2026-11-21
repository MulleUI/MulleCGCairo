# demo

#### 🛸 demo does something

It can be useful, sometimes...


## Demos

Build with `mulle-sde craft`, then run from a directory where writing a
`frames/` folder is fine.

| Executable | Description |
|---|---|
| `rotate-triangle` | Mesh-pattern Gouraud triangle; one revolution, 30 PNGs |
| `texture-triangle` | Four-color `CGFramebuffer` texture mapped onto the triangle; 30 PNGs |
| `cairo-bitmap` | Same rotating triangle, but rendered into a `CGBitmap` target and written through `CGBitmapWriteToPNGFile` |
| `cairo-headless` | Draws through `CGCairoBitmapContext` using the normal MulleCG `CGContext` API, with no window |

```sh
mulle-sde craft
mulle-sde run rotate-triangle
mulle-sde run texture-triangle
mulle-sde run cairo-bitmap
mulle-sde run cairo-headless
```

They write `frames/triangle-00.png`, `frames/texture-00.png`,
`frames/cairo-bitmap-00.png`, and `frames/cairo-headless-00.png` ... `-29.png`.

### Missing header note

The demo compiles the Cairo backend sources directly, so `CMakeLists.txt` adds
Cairo's **pkg-config** include paths (`/usr/include/cairo`,
`/usr/include/freetype2`, …) and links `freetype` explicitly. Without that,
`<cairo/cairo-ft.h>` fails on `ft2build.h`.

The demo currently links prebuilt `MulleFoundation-startup`,
`MulleFoundation`, and `MulleFoundationBase` from the `mulle-pq` cache,
because the local `MulleFoundation-startup` checkout predates the current
stage2 layout. See the `TEMPORARY` block in `CMakeLists.txt`; remove it once
that dependency is refreshed.

## mulle-sde

This is a [mulle-sde](//github.com/mulle-sde) project. mulle-sde combines
package management with cross-platform builds via **cmake**:

| Action  | Command                               | Description                         |
|---------|---------------------------------------|-------------------------------------|
| Build   | `mulle-sde craft [--release/--debug]` | Build into a local `kitchen` folder |
| Install | `mulle-sde install --prefix /usr/local https://github.com/<|GITHUB_USER|>/demo.git` | Like `make install`         |


### Manual Installation


Install the requirements:

| Requirements                                      | Description             |
|---------------------------------------------------|-------------------------|
| [some-requirement](//github.com/some/requirement) | Some requirement        |

Install into `/usr/local`:


``` sh
cmake -B build \
      -DCMAKE_INSTALL_PREFIX=/usr/local \
      -DCMAKE_PREFIX_PATH=/usr/local \
      -DCMAKE_BUILD_TYPE=Release &&
cmake --build build --config Release &&
cmake --install build --config Release
```
