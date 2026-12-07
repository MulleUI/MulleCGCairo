//
//  CGCairoBitmapContext.m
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
// CGCairoBitmapContext.m
// MulleCGCairo
//
#import "CGCairoBitmapContext.h"

#import "import-private.h"

#import <MulleCG/CGContext+Render.h>

#import "CGFunctionTable+cairo.h"

#include <cairo/cairo.h>


@implementation CGCairoBitmapContext

+ (instancetype) contextWithPixelSize:(CGPixelSize) size
{
   CGCairoBitmapContext   *context;

   context = [self alloc];
   context = [context initWithPixelSize:size];
   return( [context autorelease]);
}


+ (instancetype) contextWithPixelSize:(CGPixelSize) size
                       nameUTF8String:(char *) nameUTF8String
{
   CGCairoBitmapContext   *context;

   context = [self alloc];
   context = [context initWithPixelSize:size
                         nameUTF8String:nameUTF8String];
   return( [context autorelease]);
}


- (instancetype) initWithPixelSize:(CGPixelSize) size
{
   return( [self initWithPixelSize:size
                    nameUTF8String:"CairoBitmapContext"]);
}


- (instancetype) initWithPixelSize:(CGPixelSize) size
                    nameUTF8String:(char *) nameUTF8String
{
   self = [super initWithOSGraphicsContext:nil
                            nameUTF8String:nameUTF8String
                                   shareID:0
                                   options:0];
   if( ! self)
   {
      CGCairoTargetDone( &_target);
      return( nil);
   }

   if( ! [self _replaceTarget:size])
   {
      [self release];
      return( nil);
   }

   // This is a CPU-only context. It is not a window/GPU backend.
   _backend = UIGraphicsBackendTerminal;
   return( self);
}


- (void) dealloc
{
   CGCairoTargetDone( &_target);
   [super dealloc];
}


- (NSThread *) activeThread
{
   //
   // A headless context has no OS window to ask. It is used from the calling
   // thread only; making it active there is sufficient for CGContext's
   // assertions.
   //
   return( [NSThread currentThread]);
}


- (void) _bindTarget
{
   _cgBackend.context          = CGCairoTargetGetCairoContext( &_target);
   _cgBackend.functions        = CGCairoFunctionTable;
   _cgBackend.backendFunctions = CGCairoBackendFunctionTable;
   _fontContext                = _cgBackend.context;
}


- (BOOL) _replaceTarget:(CGPixelSize) size
{
   struct CGCairoTarget   target;

   if( size.width < 1 || size.height < 1)
      return( NO);

   if( ! CGCairoTargetIsNull( &_target) &&
       CGPixelSizeEqualToPixelSize( size, _targetSize))
      return( YES);

   if( CGCairoTargetInit( &target, size, NULL))
      return( NO);

   CGCairoTargetDone( &_target);

   _target     = target;
   _targetSize = size;
   [self _bindTarget];
   return( YES);
}


//
// Called by CGContext's designated initializer before the OS window is
// installed. Create a tiny valid target so CGContext sees a backend context;
// the requested size is installed immediately after initialization completes.
//
- (void) _initNanoVGWithGraphicsOptions:(UIGraphicsOptions) options
                        nameUTF8String:(char *) nameUTF8String
{
   (void) options;
   (void) nameUTF8String;

   [self _replaceTarget:CGPixelSizeMake( 1, 1)];
}


- (void) _initFontBackend
{
   _fontFunctions = CGCairoFontFunctionTable;
}


- (void) _doneGraphicsBackend
{
   CGCairoTargetDone( &_target);
   _cgBackend.context = NULL;
   _fontContext       = NULL;
   _fontFunctions     = (CGFontFunctionTable) { 0 };
}


- (CGPixelSize) pixelSize
{
   return( _targetSize);
}


- (BOOL) resizeToPixelSize:(CGPixelSize) size
{
   if( _isRendering)
      return( NO);

   return( [self _replaceTarget:size]);
}


- (struct CGBitmap) bitmap
{
   return( CGCairoTargetGetBitmap( &_target));
}


- (cairo_t *) cairoContext
{
   return( CGCairoTargetGetCairoContext( &_target));
}


- (BOOL) writePNGUTF8String:(char *) path
{
   return( CGCairoTargetWritePNGFile( &_target, path) == 0);
}


//
// The generic framebuffer clear, as CGContext( CGFramebuffer) calls it.
//
// Cairo has no depth or stencil buffer, so `bits` carries no information here
// and is ignored: every clear is a color clear of the whole surface. The clip
// is reset inside the saved state, so a scissor the script left behind does
// not shrink the wipe - that has to happen while painting, and it must not
// change the state the next script run starts from.
//
- (void) clearFramebufferBits:(NSUInteger) bits color:(CGColor) color
{
   cairo_t   *cr;

   (void) bits;

   cr = CGCairoTargetGetCairoContext( &_target);
   if( ! cr)
      return;

   cairo_save( cr);
   {
      cairo_reset_clip( cr);
      cairo_set_operator( cr, CAIRO_OPERATOR_SOURCE);
      cairo_set_source_rgba( cr, color.r, color.g, color.b, color.a);
      cairo_paint( cr);
   }
   cairo_restore( cr);

   cairo_surface_flush( _target.surface);
}


- (void) flushRender
{
   CGCairoTargetFlush( &_target);
}


- (void) barrier
{
   [self flushRender];
}


//
// A screenshot of the whole canvas. -readFramebufferBitmap: already produces
// straight RGBA bytes and flushes the target, so this is only the rect.
//
- (struct CGBitmap) framebufferBitmap
{
   CGPixelRect   rect;

   rect.origin.x = 0;
   rect.origin.y = 0;
   rect.size     = _targetSize;

   return( [self readFramebufferBitmap:rect
                 framebufferBitmapType:CGFramebufferRGBABytes
                             allocator:NULL]);
}


//
// The Cairo target is its own framebuffer, so a readback needs no GPU and no
// bound framebuffer: it is a crop of pixels that are already in memory. One
// batch read through the bitmap API takes care of the ARGB32 channel order
// and of unpremultiplying, so the script sees the same straight RGBA it would
// get from a browser canvas.
//
- (struct CGBitmap) readFramebufferBitmap:(CGPixelRect) rect
                    framebufferBitmapType:(CGFramebufferBitmapType) fType
                                allocator:(struct mulle_allocator *) allocator
{
   return( CGCairoTargetReadFramebufferBitmap( &_target,
                                               _targetSize,
                                               rect,
                                               fType,
                                               allocator));
}

@end
