//
//  CGContext+cairo.m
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

#import "CGContext+cairo.h"

#import "import-private.h"

#import "CGFunctionTable+cairo.h"

#import "_MulleCGBackend.h"
#include <cairo/cairo.h>



@implementation CGLayoutContext( cairo)

- (void) _initFontBackend
{
   _fontFunctions = CGCairoFontFunctionTable;
}

@end


@implementation CGContext( cairo)

- (void) _initCairoWithGraphicsOptions:(UIGraphicsOptions) options
                        nameUTF8String:(char *) nameUTF8String
{
   cairo_surface_t   *surface;
   cairo_t           *cr;

   (void) options;

   if( _cgBackend.context)
      return;

#if MULLE_CG_CAIRO_BACKEND_KIND != MULLE_CG_CAIRO_BACKEND_IMAGE_ID
# error "Selected Cairo backend is not implemented yet in MulleCGCairo"
#endif

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 1, 1);
   if( cairo_surface_status( surface) != CAIRO_STATUS_SUCCESS)
   {
      cairo_surface_destroy( surface);
      return;
   }

   cr = cairo_create( surface);
   cairo_surface_destroy( surface);
   if( cairo_status( cr) != CAIRO_STATUS_SUCCESS)
   {
      cairo_destroy( cr);
      return;
   }

   _cgBackend.context          = cr;
   _cgBackend.functions        = CGCairoFunctionTable;
   _cgBackend.backendFunctions = CGCairoBackendFunctionTable;
}


- (void) _initNanoVGWithGraphicsOptions:(UIGraphicsOptions) options
                        nameUTF8String:(char *) nameUTF8String
{
   [self _initCairoWithGraphicsOptions:options
                        nameUTF8String:nameUTF8String];
}


- (void) _initGraphicsBackend
{
   [self _initCairoWithGraphicsOptions:0
                        nameUTF8String:NULL];
}


- (void) _doneGraphicsBackend
{
   if( ! _cgBackend.context)
      return;
   cairo_destroy( (cairo_t *) _cgBackend.context);
   _cgBackend.context = NULL;
}


//
// Between two frame draws the window resets the context, so that a
// delegate can draw without inheriting the previous frame's clip and
// transform.
//
- (void) reset
{
   if( ! _cgBackend.context)
      return;
   if( _cgBackend.functions.reset)
      _cgBackend.functions.reset( _cgBackend.context);
}

@end


//
// Images are Cairo surfaces in the context state, not GPU textures. The
// textureID is therefore just the handle into the context's image list.
//
@implementation CGContext( cairoTexture)

- (CGTextureID) textureIDWithRGBABytes:(void *) bytes
                            bitmapSize:(CGPixelSize) size
                          textureFlags:(NSUInteger) textureFlags
{
   if( ! _cgBackend.context || ! bytes)
      return( CGTextureIDInvalid);
   if( size.width < 1 || size.height < 1)
      return( CGTextureIDInvalid);
   if( ! _cgBackend.functions.createImageRGBA)
      return( CGTextureIDInvalid);

   return( _cgBackend.functions.createImageRGBA( _cgBackend.context,
                                                 (NSInteger) size.width,
                                                 (NSInteger) size.height,
                                                 textureFlags,
                                                 bytes));
}


- (CGTextureID) textureIDWithFileCData:(struct mulle_data) fileCData
                          textureFlags:(NSUInteger) textureFlags
{
   if( ! _cgBackend.context || ! fileCData.bytes)
      return( CGTextureIDInvalid);
   if( ! _cgBackend.functions.createImageMem)
      return( CGTextureIDInvalid);

   return( _cgBackend.functions.createImageMem( _cgBackend.context,
                                                (NSInteger) textureFlags,
                                                fileCData.bytes,
                                                fileCData.length));
}


- (CGTextureID) textureIDWithContentsOfFileUTF8String:(char *) filename
                                         textureFlags:(NSUInteger) textureFlags
{
   if( ! _cgBackend.context || ! filename)
      return( CGTextureIDInvalid);
   if( ! _cgBackend.functions.createImage)
      return( CGTextureIDInvalid);

   return( _cgBackend.functions.createImage( _cgBackend.context,
                                             filename,
                                             textureFlags));
}


- (CGTextureID) textureIDWithGPUTexture:(CGGPUTextureID) gpuTexture
                             bitmapSize:(CGPixelSize) size
                           textureFlags:(NSUInteger) textureFlags
{
   (void) gpuTexture;
   (void) size;
   (void) textureFlags;

   // no GPU textures without a GPU
   return( CGTextureIDInvalid);
}


- (CGGPUTextureID) gpuTextureForTextureID:(CGTextureID) textureID
{
   (void) textureID;
   return( NULL);
}


- (void) setRGBABytes:(void *) bytes
         forTextureID:(CGTextureID) textureID
{
   if( ! _cgBackend.context || ! bytes || textureID == CGTextureIDInvalid)
      return;
   if( ! _cgBackend.functions.updateImage)
      return;

   _cgBackend.functions.updateImage( _cgBackend.context, textureID, bytes);
}


- (CGPixelSize) bitmapSizeForTextureID:(CGTextureID) textureID
{
   if( ! _cgBackend.context || textureID == CGTextureIDInvalid)
      return( CGPixelSizeMake( 0, 0));
   if( ! _cgBackend.functions.imageSize)
      return( CGPixelSizeMake( 0, 0));

   return( _cgBackend.functions.imageSize( _cgBackend.context, textureID));
}


- (void) deleteTextureIDs
{
}


- (void) deleteGPUFramebuffers
{
}


- (void) deleteTextureID:(CGTextureID) textureID
{
   if( ! _cgBackend.context || textureID == CGTextureIDInvalid)
      return;
   if( ! _cgBackend.functions.deleteImage)
      return;

   _cgBackend.functions.deleteImage( _cgBackend.context, textureID);
}


- (void) forgetTextureID:(CGTextureID) textureID
{
   // images are not shared between contexts, so there is nothing to forget
   (void) textureID;
}


- (void) deleteGPUFramebuffer:(CGGPUFramebuffer *) gpuFramebuffer
{
   if( ! _cgBackend.context || ! gpuFramebuffer)
      return;
   if( ! _cgBackend.backendFunctions.deleteFramebuffer)
      return;

   _cgBackend.backendFunctions.deleteFramebuffer( _cgBackend.context, gpuFramebuffer);
}

@end
