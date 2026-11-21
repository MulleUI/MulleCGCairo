//
//  CGFramebuffer+cairo.m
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
#import "import-private.h"

#import <MulleCG/CGFramebuffer.h>
#import <MulleCG/CGContext.h>
#import <MulleCG/CGContext+CGFramebuffer.h>
#import <MulleCG/CGContext+Drawing.h>
#import <MulleCG/CGContext+Render.h>

#include <mulle-frame/CGFrame.h>


@implementation CGFramebuffer( cairo)

@dependency CGFramebuffer( CGLayerRender);

- (instancetype) initWithBitmapSize:(CGPixelSize) bitmapSize
                       textureFlags:(NSUInteger) textureFlags
                     nameUTF8String:(char *) nameUTF8String
                            context:(CGContext *) context
{
   void *   gpuFramebuffer;
   int      textureID;

   assert( context && [context isKindOfClass:[CGContext class]]);

   if( bitmapSize.width == 0 || bitmapSize.height == 0)
   {
      [self release];
      return( nil);
   }

   gpuFramebuffer = CGContextBFN( context)->createFramebuffer( CGContextVG( context),
                                                               (int) bitmapSize.width,
                                                               (int) bitmapSize.height,
                                                               (int) textureFlags);
   if( ! gpuFramebuffer)
   {
      [self release];
      return( nil);
   }

   textureID = CGContextBFN( context)->framebufferTextureID( CGContextVG( context),
                                                             gpuFramebuffer);
   if( textureID == CGTextureIDInvalid)
   {
      CGContextBFN( context)->deleteFramebuffer( CGContextVG( context), gpuFramebuffer);
      [self release];
      return( nil);
   }

   _gpuFramebuffer = gpuFramebuffer;

   self = [self initWithTextureID:textureID
                       bitmapSize:bitmapSize
                     textureFlags:textureFlags
                   nameUTF8String:nameUTF8String
                          context:context];
   if( ! self)
   {
      _gpuFramebuffer = NULL;
      CGContextBFN( context)->deleteFramebuffer( CGContextVG( context), gpuFramebuffer);
   }
   return( self);
}


- (instancetype) initWithImage:(CGImage *) image
                  textureFlags:(NSUInteger) textureFlags
                nameUTF8String:(char *) nameUTF8String
                       context:(CGContext *) context
{
   CGPixelSize                   bitmapSize;
   struct CGContextFramebuffer   old;
   struct CGFrameInfo            frameInfo;
   struct CGFrameInfo            oldFrameInfo;
   CGRect                        rect;

   assert( [image context] == context);
   assert( [context conformsToProtocol:@protocol(UIGraphicsDrawing)]);

   bitmapSize = [image bitmapSize];
   self = [self initWithBitmapSize:bitmapSize
                      textureFlags:textureFlags
                    nameUTF8String:nameUTF8String
                           context:context];
   if( ! self)
      return( self);

   frameInfo    = CGFrameInfoFBMake( bitmapSize, 1.0, 1.0);
   old          = [context bindFramebuffer:CGContextFramebufferMakeWithFramebuffer( self)];
   oldFrameInfo = [context bindRender:&frameInfo];
   {
      rect = CGRectMake( 0.0f, 0.0f, bitmapSize.width, bitmapSize.height);
      [(id <UIGraphicsDrawing>) context drawRect:rect
                                          image:image
                                          scale:1.0];
   }
   [context bindRender:&oldFrameInfo];
   [context bindFramebuffer:old];

   return( self);
}


- (void) _bindToContext
{
   assert( CGContextIsActiveInCurrentThread( _context));

   CGContextBFN( _context)->bindFramebuffer( CGContextVG( _context), _gpuFramebuffer);
}


- (void) _unbindFromContext
{
   assert( CGContextIsActiveInCurrentThread( _context));

   CGContextBFN( _context)->bindFramebuffer( CGContextVG( _context), NULL);
   [self setInitializedFramebuffer:YES];
}

@end
