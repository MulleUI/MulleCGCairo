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
