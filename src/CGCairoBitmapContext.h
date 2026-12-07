//
//  CGCairoBitmapContext.h
//  MulleCGCairo
//
//  Copyright (c) 2026 Nat! - Mulle kybernetiK.
//  All rights reserved.
//
//
//  Redistribution and use in source and binary forms, with or without
//  modification, are permitted provided that the following conditions are met:
//
//  Redistributions of source code must retain the above copyright notice, this
//  list of conditions and the following disclaimer.
//
//  Redistributions in binary form must reproduce the above copyright notice,
//  this list of conditions and the following disclaimer in the documentation
//  and/or other materials provided with the distribution.
//
//  Neither the name of Mulle kybernetiK nor the names of its contributors
//  may be used to endorse or promote products derived from this software
//  without specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
//  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
//  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
//  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
//  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
//  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
//  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//  POSSIBILITY OF SUCH DAMAGE.
//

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
