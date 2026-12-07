//
//  CGCairoTarget.m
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
// CGCairoTarget.m
// MulleCGCairo
//
// Headless Cairo target. Cairo writes directly into a CGBitmap's bytes, so
// the same pixel buffer can be handed to CGBitmapWriteToPNGFile, another
// backend, or a future window presenter without an intermediate copy.
//
#import "CGCairoTarget.h"

#import "import-private.h"

#include <cairo/cairo.h>
#include <string.h>


int   CGCairoTargetInit( struct CGCairoTarget *target,
                         struct CGPixelSize size,
                         struct mulle_allocator *allocator)
{
   struct CGBitmapInfo   info;
   cairo_surface_t       *surface;
   cairo_t               *context;
   void                  *bytes;
   size_t                length;

   if( ! target)
      return( -1);

   memset( target, 0, sizeof( *target));

   info = CGBitmapInfoMakeWH( size.width,
                              size.height,
                              0,
                              CGBitmapEncodingNativeARGB32);
   if( info.encoding == CGBitmapEncodingUnknown ||
       info.size.width < 1 ||
       info.size.height < 1)
      return( -1);

   allocator = allocator ? allocator : &mulle_default_allocator;
   length    = CGBitmapInfoGetAllocationLength( info);
   if( ! length)
      return( -1);

   bytes = mulle_allocator_malloc( allocator, length);
   if( ! bytes)
      return( -1);
   memset( bytes, 0, length);

   target->bitmap = CGBitmapMake( bytes, info, allocator);

   //
   // Cairo validates the stride and surface size while creating the surface.
   // The data is borrowed: cairo_surface_destroy() does not free it, and
   // CGBitmapDone() owns the allocation.
   //
   surface = cairo_image_surface_create_for_data( bytes,
                                                  CAIRO_FORMAT_ARGB32,
                                                  (int) info.size.width,
                                                  (int) info.size.height,
                                                  (int) info.stride);
   if( ! surface || cairo_surface_status( surface) != CAIRO_STATUS_SUCCESS)
   {
      if( surface)
         cairo_surface_destroy( surface);
      CGBitmapDone( target->bitmap);
      memset( target, 0, sizeof( *target));
      return( -1);
   }

   context = cairo_create( surface);
   if( ! context || cairo_status( context) != CAIRO_STATUS_SUCCESS)
   {
      if( context)
         cairo_destroy( context);
      cairo_surface_destroy( surface);
      CGBitmapDone( target->bitmap);
      memset( target, 0, sizeof( *target));
      return( -1);
   }

   target->surface = surface;
   target->context = context;
   return( 0);
}


void   CGCairoTargetDone( struct CGCairoTarget *target)
{
   if( ! target)
      return;

   if( target->context)
      cairo_destroy( target->context);
   if( target->surface)
      cairo_surface_destroy( target->surface);

   CGBitmapDone( target->bitmap);
   memset( target, 0, sizeof( *target));
}


void   CGCairoTargetFlush( struct CGCairoTarget *target)
{
   if( target && target->surface)
      cairo_surface_flush( target->surface);
}


int   CGCairoTargetWritePNGFile( struct CGCairoTarget *target,
                                 char *filename)
{
   if( CGCairoTargetIsNull( target) || ! filename)
      return( -1);

   CGCairoTargetFlush( target);
   return( CGBitmapWriteToPNGFile( target->bitmap, filename));
}


struct CGBitmap
   CGCairoTargetReadFramebufferBitmap( struct CGCairoTarget *target,
                                       struct CGPixelSize targetSize,
                                       CGPixelRect rect,
                                       CGFramebufferBitmapType type,
                                       struct mulle_allocator *allocator)
{
   struct CGBitmap        bitmap;
   struct CGBitmapInfo    info;
   void                  *bytes;
   size_t                 length;
   int                    x0, y0;
   int                    w, h;

   memset( &bitmap, 0, sizeof( bitmap));

   if( type != CGFramebufferRGBABytes)
      return( bitmap);
   if( CGCairoTargetIsNull( target))
      return( bitmap);

   //
   // clip, so that a read that runs off the canvas returns the part that is
   // there instead of reading behind the bitmap
   //
   x0 = (int) rect.origin.x;
   y0 = (int) rect.origin.y;
   w  = (int) rect.size.width;
   h  = (int) rect.size.height;

   if( x0 < 0)
   {
      w += x0;
      x0 = 0;
   }
   if( y0 < 0)
   {
      h += y0;
      y0 = 0;
   }
   if( x0 + w > (int) targetSize.width)
      w = (int) targetSize.width - x0;
   if( y0 + h > (int) targetSize.height)
      h = (int) targetSize.height - y0;
   if( w < 1 || h < 1)
      return( bitmap);

   info = CGBitmapInfoMakeWH( w, h, 0, CGBitmapEncodingRGBABytes);
   if( info.encoding == CGBitmapEncodingUnknown)
      return( bitmap);

   length    = CGBitmapInfoGetAllocationLength( info);
   allocator = allocator ? allocator : &mulle_default_allocator;
   bytes     = mulle_allocator_malloc( allocator, length);
   if( ! bytes)
      return( bitmap);

   memset( bytes, 0, length);
   bitmap = CGBitmapMake( bytes, info, allocator);

   CGCairoTargetFlush( target);

   if( ! CGBitmapGetRGBABytes( target->bitmap,
                               CGPixelRectMake( x0, y0, w, h),
                               bitmap.bytes,
                               info.stride))
   {
      CGBitmapDone( bitmap);
      return( CGBitmapNull);
   }

   return( bitmap);
}
