//
//  CGCairoContext.m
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
//  CGCairoContext.m
//  MulleCGCairo
//
//  Future-method defaults shared by Cairo-backed CGContext subclasses.
//

#import "CGCairoContext.h"

#import "import-private.h"

#import <MulleCG/CGContext+Render.h>
#import <MulleCG/CGContext+CGFramebuffer.h>


// GPU future methods from MulleCGNanovg, declared locally so MulleCGCairo
// does not need a dependency on the nanovg package.
@interface CGContext( CGCairoGPUFuture)

- (void) barrier;
- (struct CGBitmap) framebufferBitmap;
- (void) bindImage:(CGImage *) image
     toTextureUnit:(NSUInteger) index;

@end


@implementation CGCairoContext

+ (BOOL) supportsAntiAliasing
{
   return( NO);
}


- (void) setViewport:(CGPixelRect) rect
{
   _viewport = rect;
}


- (CGPixelRect) viewport
{
   return( _viewport);
}


- (void) suspendRender
{
}


- (void) flushRender
{
}


- (void) resumeRender
{
}


- (void) changeRender:(struct CGFrameInfo *) info
{
   if( info)
      _currentFrameInfo = *info;
}


- (void *) gpuTextureForImageID:(NSInteger) textureID
{
   return( NULL);
}


- (struct CGBitmap) readFramebufferBitmap:(CGPixelRect) rect
                    framebufferBitmapType:(CGFramebufferBitmapType) type
                                allocator:(struct mulle_allocator *) allocator
{
   return( CGBitmapNull);
}


- (struct CGBitmap) RGBABytesBitmapOfImage:(CGImage *) image
                                 allocator:(struct mulle_allocator *) allocator
{
   return( CGBitmapNull);
}


- (void) clearFramebufferBits:(NSUInteger) bits
                        color:(CGColor) color
{
}


- (NSUInteger) framebufferBitsWithColorBit:(BOOL) flag
{
   return( _framebufferBits);
}


- (void) bindGPUFramebuffer:(void *) framebuffer
{
}


- (void) bindDefaultGPUFramebuffer
{
}


- (void) bindImage:(CGImage *) image
     toTextureUnit:(NSUInteger) index
{
}


- (void) barrier
{
}


- (struct CGBitmap) framebufferBitmap
{
   return( CGBitmapNull);
}


- (CGPixelSize) bitmapSizeOfFramebuffer:(struct CGContextFramebuffer) fb
{
   if( fb.type == CGContextLayerFramebuffer
       || fb.type == CGContextLayerMultiSampleFramebuffer)
      return( [(CGFramebuffer *) fb.handle bitmapSize]);
   return( _currentFrameInfo.window.framebufferSize);
}

@end
