//
// CGCairoBitmapContext.h
// MulleCGCairo
//
// A headless CGContext that draws through Cairo into a CGBitmap. It has no
// OS window, GL context, or presentation dependency. Draw with the normal
// MulleCG API, then write the bitmap as PNG.
//
#import "import.h"
#import "CGCairoContext.h"
#import "CGCairoTarget.h"

typedef struct _cairo   cairo_t;


@interface CGCairoBitmapContext : CGCairoContext
{
   struct CGCairoTarget   _target;
   CGPixelSize            _targetSize;
}

+ (instancetype) contextWithPixelSize:(CGPixelSize) size;
+ (instancetype) contextWithPixelSize:(CGPixelSize) size
                       nameUTF8String:(char *) nameUTF8String;

- (instancetype) initWithPixelSize:(CGPixelSize) size;
- (instancetype) initWithPixelSize:(CGPixelSize) size
                    nameUTF8String:(char *) nameUTF8String;

- (CGPixelSize) pixelSize;

//
// Recreate the Cairo surface and bitmap when the size changes. Returns NO if
// the requested surface could not be created; the previous surface is left
// untouched in that case.
//
- (BOOL) resizeToPixelSize:(CGPixelSize) size;

- (struct CGBitmap) bitmap;
- (cairo_t *) cairoContext;

- (BOOL) writePNGUTF8String:(char *) path;

//
// The backend half of MulleCG's generic framebuffer contract
// (CGContext( CGFramebufferGPUFuture)). A program that only wants to clear
// its canvas, or take a screenshot of it, calls -clearFramebuffer and
// -framebufferBitmap on the CGContext and never sees Cairo.
//
// A Cairo image surface has exactly one buffer and it is the color buffer, so
// any clear request paints the whole surface with `color`, whatever `bits`
// asks for. The paint uses the source operator and a reset clip, so the
// previous frame is replaced and a transform or clip that a script left
// behind can neither move nor shrink the wipe.
//
- (void) clearFramebufferBits:(NSUInteger) bits color:(CGColor) color;

//
// A screenshot: the whole canvas as straight (unpremultiplied), top-down RGBA
// bytes in a freshly allocated bitmap that the caller owns and frees with
// CGBitmapDone. It is -readFramebufferBitmap: over the full canvas, which is
// what the other backends' -framebufferBitmap does as well.
//
- (struct CGBitmap) framebufferBitmap;

//
// Cairo's framebuffer is the target bitmap itself, so a readback is a crop,
// not a GPU operation. Returns straight (not premultiplied), top-down RGBA
// bytes in a freshly allocated bitmap that the caller owns and frees with
// CGBitmapDone. The rect is clipped to the canvas; a rect entirely outside
// it, or a bitmap type other than CGFramebufferRGBABytes, returns
// CGBitmapNull.
//
- (struct CGBitmap) readFramebufferBitmap:(CGPixelRect) rect
                    framebufferBitmapType:(CGFramebufferBitmapType) fType
                                allocator:(struct mulle_allocator *) allocator;

@end
