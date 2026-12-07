//
//  CGCairoTarget.h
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
// CGCairoTarget.h
// MulleCGCairo
//
// A Cairo image surface backed by a CGBitmap. This is the headless side of
// the Cairo backend: it owns pixels, but knows nothing about windows, GL,
// Wayland, or presentation.
//
#import "import.h"

typedef struct _cairo           cairo_t;
typedef struct _cairo_surface   cairo_surface_t;


struct CGCairoTarget
{
   struct CGBitmap        bitmap;
   cairo_surface_t       *surface;
   cairo_t               *context;
};


//
// The bitmap is in `CGBitmapEncodingNativeARGB32`, which is exactly the
// premultiplied native-endian layout Cairo's CAIRO_FORMAT_ARGB32 uses.
//
MULLE_CG_CAIRO_GLOBAL
int   CGCairoTargetInit( struct CGCairoTarget *target,
                         struct CGPixelSize size,
                         struct mulle_allocator *allocator);

MULLE_CG_CAIRO_GLOBAL
void  CGCairoTargetDone( struct CGCairoTarget *target);

MULLE_CG_CAIRO_GLOBAL
void  CGCairoTargetFlush( struct CGCairoTarget *target);

//
// Write the target through CGBitmapWriteToPNGFile, so the PNG path exercises
// the encoding-aware unpremultiply/channel-order conversion.
//
MULLE_CG_CAIRO_GLOBAL
int   CGCairoTargetWritePNGFile( struct CGCairoTarget *target,
                                 char *filename);

//
// Read a clipped rectangle of the target as straight, top-down RGBA bytes.
// The returned bitmap belongs to the caller and must be released with
// CGBitmapDone. Bitmap types other than CGFramebufferRGBABytes, or a rect
// entirely outside the target, return CGBitmapNull.
//
MULLE_CG_CAIRO_GLOBAL
struct CGBitmap
   CGCairoTargetReadFramebufferBitmap( struct CGCairoTarget *target,
                                       struct CGPixelSize targetSize,
                                       CGPixelRect rect,
                                       CGFramebufferBitmapType type,
                                       struct mulle_allocator *allocator);

static inline int
   CGCairoTargetIsNull( struct CGCairoTarget *target)
{
   return( ! target || ! target->context || CGBitmapIsNull( target->bitmap));
}


static inline struct CGBitmap
   CGCairoTargetGetBitmap( struct CGCairoTarget *target)
{
   return( target ? target->bitmap : CGBitmapNull);
}


static inline cairo_t *
   CGCairoTargetGetCairoContext( struct CGCairoTarget *target)
{
   return( target ? target->context : NULL);
}
