//
//  CGFunctionTable+cairo.m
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
// CGFunctionTable+cairo.c
// MulleCGCairo
//
// Cairo implementation of the CGFunctionTable drawing backend.
//
#import "CGFunctionTable+cairo.h"

#import "import-private.h"

#include <cairo/cairo.h>
#if defined( CAIRO_HAS_FT_FONT)
# include <cairo/cairo-ft.h>
# include <ft2build.h>
# include FT_FREETYPE_H
#endif
#include <float.h>
#include <limits.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef M_PI
# define M_PI 3.14159265358979323846
#endif

#ifndef M_PI_2
# define M_PI_2 (M_PI * 0.5)
#endif

#define ROOTCR ((cairo_t *) ctx)
#define CR (_active_cr( ctx))

//
// The paint, the alpha and the font state of a Cairo context live in
// mulle_cairo_state and not in the cairo gstate, so cairo_save alone does not
// bring them back. This is the snapshot -push_save takes, one per nesting
// level, so that save/restore behaves like NanoVG's and a script's fillStyle
// can not leak into what it draws after the restore.
//
// A path clip, kept in device space, so that it can be replayed after the CTM
// changed. The list is reference counted, because a save/restore snapshot
// shares it with the live state.
//
struct mulle_cairo_clip_path
{
   cairo_path_t                    *path;
   int                             refs;
   struct mulle_cairo_clip_path    *next;
};


struct mulle_cairo_saved_state
{
   CGColor             fill_color;
   CGColor             stroke_color;
   CGColor             text_color;
   CGColor             text_background_color;
   CGFloat             global_alpha;
   CGFloat             font_size;
   CGFloat             text_letter_spacing;
   CGFloat             text_line_height;
   CGCombinedTextAlign text_align;
   cairo_antialias_t   text_antialias;
   CGFontID            current_font_id;
   cairo_pattern_t     *fill_pattern;
   cairo_pattern_t     *stroke_pattern;
   struct mulle_cairo_clip_path   *clip_paths;
   CGRect              scissor;
   int                 has_scissor;
   struct mulle_cairo_saved_state   *next;
};


struct mulle_cairo_state
{
   CGColor           fill_color;
   CGColor           stroke_color;
   CGColor           text_color;
   CGColor           text_background_color;
   CGFloat           global_alpha;
   CGFloat           font_size;
   CGFloat           text_letter_spacing;
   CGFloat           text_line_height;
   CGCombinedTextAlign text_align;
   NSInteger         save_depth;
   struct mulle_cairo_saved_state   *saved_states;
   cairo_pattern_t   *fill_pattern;
   cairo_pattern_t   *stroke_pattern;
   struct mulle_cairo_image  *images;
   CGTextureID       next_texture_id;
   struct mulle_cairo_font   *fonts;
   CGFontID          next_font_id;
   CGFontID          current_font_id;
   cairo_antialias_t text_antialias;
   struct mulle_cairo_clip_path     *clip_paths;
   CGRect            scissor;
   int               has_scissor;
   struct mulle_cairo_framebuffer   *framebuffers;
   struct mulle_cairo_framebuffer   *bound_framebuffer;
#if defined( CAIRO_HAS_FT_FONT)
   FT_Library        ft_library;
   int               has_ft_library;
#endif
};


struct mulle_cairo_framebuffer
{
   cairo_surface_t                  *surface;
   cairo_t                          *cr;
   int                              width;
   int                              height;
   int                              image_flags;
   CGTextureID                      image_id;
   struct mulle_cairo_framebuffer   *next;
};

static cairo_user_data_key_t   mulle_cairo_state_key;

struct mulle_cairo_image
{
   CGTextureID                 texture_id;
   NSInteger                   width;
   NSInteger                   height;
   NSUInteger                  texture_flags;
   cairo_surface_t             *surface;
   struct mulle_cairo_image    *next;
};

struct mulle_cairo_png_stream
{
   unsigned char   *curr;
   size_t          remaining;
};

struct mulle_cairo_font
{
   CGFontID                   font_id;
   char                       *name;
   char                       *filename;
#if defined( CAIRO_HAS_FT_FONT)
   FT_Face                    ft_face;
   cairo_font_face_t          *cairo_font_face;
   void                       *font_data;
   size_t                     font_data_length;
   int                        owns_font_data;
#endif
   struct mulle_cairo_font_fallback
   {
      CGFontID                            font_id;
      struct mulle_cairo_font_fallback    *next;
   }                          *fallbacks;
   struct mulle_cairo_font    *next;
};

static NSUInteger   _textBreakLines( void *ctx,
                                     char *s,
                                     size_t length,
                                     CGFloat breakRowWidth,
                                     struct UITextRow *rows,
                                     NSUInteger maxRows,
                                     size_t textRowSize);
static cairo_t   *_active_cr( void *ctx);
static void   _retain_clip_paths( struct mulle_cairo_clip_path *paths);
static void   _release_clip_paths( struct mulle_cairo_clip_path *paths);


static CGFloat   _clamp01( CGFloat value)
{
   if( value < 0.0)
      return( 0.0);
   if( value > 1.0)
      return( 1.0);
   return( value);
}


static char   *_strdup0( char *s)
{
   char     *copy;
   size_t   n;

   if( ! s)
      return( NULL);
   n = strlen( s);
   copy = malloc( n + 1);
   if( ! copy)
      return( NULL);
   memcpy( copy, s, n);
   copy[ n] = 0;
   return( copy);
}


static void   _destroy_fonts( struct mulle_cairo_state *state)
{
   struct mulle_cairo_font            *font;
   struct mulle_cairo_font            *next_font;
   struct mulle_cairo_font_fallback   *fallback;
   struct mulle_cairo_font_fallback   *next_fallback;

   if( ! state)
      return;

   for( font = state->fonts; font; font = next_font)
   {
      next_font = font->next;
      for( fallback = font->fallbacks; fallback; fallback = next_fallback)
      {
         next_fallback = fallback->next;
         free( fallback);
      }
#if defined( CAIRO_HAS_FT_FONT)
      if( font->cairo_font_face)
         cairo_font_face_destroy( font->cairo_font_face);
      if( font->ft_face)
         FT_Done_Face( font->ft_face);
      if( font->owns_font_data && font->font_data)
         free( font->font_data);
#endif
      free( font->name);
      free( font->filename);
      free( font);
   }
   state->fonts = NULL;
#if defined( CAIRO_HAS_FT_FONT)
   if( state->has_ft_library)
   {
      FT_Done_FreeType( state->ft_library);
      state->ft_library     = NULL;
      state->has_ft_library = 0;
   }
#endif
}


static void   _destroy_state( void *p)
{
   struct mulle_cairo_state         *state;
   struct mulle_cairo_saved_state   *saved;
   struct mulle_cairo_image         *image;
   struct mulle_cairo_image         *next;
   struct mulle_cairo_framebuffer   *fb;
   struct mulle_cairo_framebuffer   *next_fb;

   state = p;
   if( ! state)
      return;

   for( image = state->images; image; image = next)
   {
      next = image->next;
      if( image->surface)
         cairo_surface_destroy( image->surface);
      free( image);
   }
   _destroy_fonts( state);
   for( fb = state->framebuffers; fb; fb = next_fb)
   {
      next_fb = fb->next;
      if( fb->cr)
         cairo_destroy( fb->cr);
      if( fb->surface)
         cairo_surface_destroy( fb->surface);
      free( fb);
   }

   // saves the script never restored
   while( (saved = state->saved_states))
   {
      state->saved_states = saved->next;
      if( saved->fill_pattern)
         cairo_pattern_destroy( saved->fill_pattern);
      if( saved->stroke_pattern)
         cairo_pattern_destroy( saved->stroke_pattern);
      _release_clip_paths( saved->clip_paths);
      free( saved);
   }

   if( state->fill_pattern)
      cairo_pattern_destroy( state->fill_pattern);
   if( state->stroke_pattern)
      cairo_pattern_destroy( state->stroke_pattern);
   _release_clip_paths( state->clip_paths);
   free( state);
}


static struct mulle_cairo_state   *_state( cairo_t *cr)
{
   cairo_status_t              status;
   struct mulle_cairo_state    *state;

   if( ! cr)
      return( NULL);

   state = (struct mulle_cairo_state *) cairo_get_user_data( cr,
                                                              &mulle_cairo_state_key);
   if( state)
      return( state);

   state = calloc( 1, sizeof( struct mulle_cairo_state));
   if( ! state)
      return( NULL);

   state->fill_color = (CGColor) { .r = 0.0, .g = 0.0, .b = 0.0, .a = 1.0 };
   state->stroke_color = (CGColor) { .r = 0.0, .g = 0.0, .b = 0.0, .a = 1.0 };
   state->text_color = (CGColor) { .r = 0.0, .g = 0.0, .b = 0.0, .a = 1.0 };
   state->text_background_color = (CGColor) { .r = 0.0, .g = 0.0, .b = 0.0, .a = 0.0 };
   state->global_alpha = 1.0;
   state->font_size = 14.0;
   state->text_line_height = 1.0;
   state->text_letter_spacing = 0.0;
   state->text_align = CGTextAlignLeft | CGTextAlignBaseline;
   state->next_texture_id = 1;
   state->next_font_id = 0;
   state->current_font_id = CGFontIDInvalid;
   state->text_antialias = CAIRO_ANTIALIAS_GRAY;
#if defined( CAIRO_HAS_FT_FONT)
   state->ft_library = NULL;
   state->has_ft_library = 0;
#endif

   status = cairo_set_user_data( cr,
                                 &mulle_cairo_state_key,
                                 state,
                                 _destroy_state);
   if( status != CAIRO_STATUS_SUCCESS)
   {
      _destroy_state( state);
      return( NULL);
   }
   return( state);
}


#if defined( CAIRO_HAS_FT_FONT)
static int   _ensure_ft_library( struct mulle_cairo_state *state)
{
   if( ! state)
      return( 0);
   if( state->has_ft_library)
      return( 1);
   if( FT_Init_FreeType( &state->ft_library))
      return( 0);
   state->has_ft_library = 1;
   return( 1);
}
#endif


static void   _replace_pattern( cairo_pattern_t **dst, cairo_pattern_t *pattern)
{
   if( *dst)
      cairo_pattern_destroy( *dst);
   *dst = pattern;
}


//
// A layout context may exist without any CGContext (text measurement, layer
// layout). Cairo still needs a cairo_t to register fonts and to measure text,
// so such calls draw into a tiny scratch surface instead of dereferencing a
// NULL context.
//
static cairo_t                     *mulle_cairo_scratch_cr;
static int                         mulle_cairo_scratch_failed;
static int                         mulle_cairo_font_backend_initialized;


static struct mulle_cairo_state   *_font_state( void);


static void   _done_font_backend( void)
{
   cairo_t   *cr;

   _destroy_fonts( _font_state());

   cr = mulle_cairo_scratch_cr;
   if( cr)
   {
      mulle_cairo_scratch_cr = NULL;
      cairo_destroy( cr);
   }
}


//
// Fonts are Cairo font faces, which are independent of the surface they are
// drawn on. Keeping them in one process wide registry lets a layout context
// create a font without a graphics context and still have the window context
// draw with it later.
//
static struct mulle_cairo_state   *_font_state( void)
{
   static struct mulle_cairo_state   fontState;

   if( ! mulle_cairo_font_backend_initialized)
   {
      fontState.next_font_id    = 0;
      fontState.current_font_id = CGFontIDInvalid;
      mulle_cairo_font_backend_initialized = 1;
      atexit( _done_font_backend);
   }
   return( &fontState);
}


static cairo_t   *_scratch_cr( void)
{
   cairo_surface_t     *surface;

   if( mulle_cairo_scratch_cr || mulle_cairo_scratch_failed)
      return( mulle_cairo_scratch_cr);

   if( ! mulle_cairo_font_backend_initialized)
      (void) _font_state();  // registers the atexit cleanup

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 1, 1);
   if( cairo_surface_status( surface) != CAIRO_STATUS_SUCCESS)
   {
      cairo_surface_destroy( surface);
      mulle_cairo_scratch_failed = 1;
      return( NULL);
   }

   mulle_cairo_scratch_cr = cairo_create( surface);
   cairo_surface_destroy( surface);
   if( cairo_status( mulle_cairo_scratch_cr) != CAIRO_STATUS_SUCCESS)
   {
      cairo_destroy( mulle_cairo_scratch_cr);
      mulle_cairo_scratch_cr     = NULL;
      mulle_cairo_scratch_failed = 1;
   }
   return( mulle_cairo_scratch_cr);
}


static cairo_t   *_active_cr( void *ctx)
{
   struct mulle_cairo_state   *state;

   if( ! ctx)
   {
      ctx = _scratch_cr();
      if( ! ctx)
         return( NULL);
   }

   state = _state( ROOTCR);
   if( state && state->bound_framebuffer && state->bound_framebuffer->cr)
      return( state->bound_framebuffer->cr);
   return( ROOTCR);
}


static void   _push_save( void *ctx)
{
   struct mulle_cairo_state         *state;
   struct mulle_cairo_saved_state   *saved;

   state = _state( CR);
   if( ! state)
   {
      cairo_save( CR);
      return;
   }

   //
   // allocate before saving: a save either happens completely or not at all,
   // so that every cairo_save has its cairo_restore and one snapshot
   //
   saved = calloc( 1, sizeof( *saved));
   if( ! saved)
      return;

   saved->fill_color            = state->fill_color;
   saved->stroke_color          = state->stroke_color;
   saved->text_color            = state->text_color;
   saved->text_background_color = state->text_background_color;
   saved->global_alpha          = state->global_alpha;
   saved->font_size             = state->font_size;
   saved->text_letter_spacing   = state->text_letter_spacing;
   saved->text_line_height      = state->text_line_height;
   saved->text_align            = state->text_align;
   saved->text_antialias        = state->text_antialias;
   saved->current_font_id       = state->current_font_id;
   saved->fill_pattern          = state->fill_pattern
                                  ? cairo_pattern_reference( state->fill_pattern)
                                  : NULL;
   saved->stroke_pattern        = state->stroke_pattern
                                  ? cairo_pattern_reference( state->stroke_pattern)
                                  : NULL;
   saved->clip_paths            = state->clip_paths;
   saved->scissor               = state->scissor;
   saved->has_scissor           = state->has_scissor;
   _retain_clip_paths( saved->clip_paths);
   saved->next                  = state->saved_states;
   state->saved_states          = saved;

   cairo_save( CR);
   ++state->save_depth;
}


static void   _pop_save( void *ctx)
{
   struct mulle_cairo_state         *state;
   struct mulle_cairo_saved_state   *saved;

   state = _state( CR);
   if( ! state)
   {
      cairo_restore( CR);
      return;
   }

   if( state->save_depth <= 0)
      return;

   cairo_restore( CR);
   --state->save_depth;

   saved = state->saved_states;
   if( ! saved)
      return;

   state->saved_states = saved->next;

   state->fill_color            = saved->fill_color;
   state->stroke_color          = saved->stroke_color;
   state->text_color            = saved->text_color;
   state->text_background_color = saved->text_background_color;
   state->global_alpha          = saved->global_alpha;
   state->font_size             = saved->font_size;
   state->text_letter_spacing   = saved->text_letter_spacing;
   state->text_line_height      = saved->text_line_height;
   state->text_align            = saved->text_align;
   state->text_antialias        = saved->text_antialias;
   state->current_font_id       = saved->current_font_id;

   // cairo_restore brought the cairo clip back, the bookkeeping follows
   _release_clip_paths( state->clip_paths);
   state->clip_paths  = saved->clip_paths;
   state->scissor     = saved->scissor;
   state->has_scissor = saved->has_scissor;

   // transfers the reference the snapshot held
   _replace_pattern( &state->fill_pattern, saved->fill_pattern);
   _replace_pattern( &state->stroke_pattern, saved->stroke_pattern);
   free( saved);
}


static void   _set_fill_source( void *ctx)
{
   struct mulle_cairo_state   *state;
   CGFloat                    alpha;

   state = _state( CR);
   if( ! state)
      return;

   alpha = _clamp01( state->global_alpha);
   if( state->fill_pattern)
   {
      cairo_set_source( CR, state->fill_pattern);
      return;
   }

   cairo_set_source_rgba( CR,
                          state->fill_color.r,
                          state->fill_color.g,
                          state->fill_color.b,
                          _clamp01( state->fill_color.a * alpha));
}


static void   _set_stroke_source( void *ctx)
{
   struct mulle_cairo_state   *state;
   CGFloat                    alpha;

   state = _state( CR);
   if( ! state)
      return;

   alpha = _clamp01( state->global_alpha);
   if( state->stroke_pattern)
   {
      cairo_set_source( CR, state->stroke_pattern);
      return;
   }

   cairo_set_source_rgba( CR,
                          state->stroke_color.r,
                          state->stroke_color.g,
                          state->stroke_color.b,
                          _clamp01( state->stroke_color.a * alpha));
}


static cairo_pattern_t   *_linear_gradient( CGPoint start,
                                            CGPoint end,
                                            CGColor startColor,
                                            CGColor endColor,
                                            CGFloat alpha)
{
   cairo_pattern_t   *pattern;

   pattern = cairo_pattern_create_linear( start.x, start.y, end.x, end.y);
   cairo_pattern_add_color_stop_rgba( pattern, 0.0,
                                      startColor.r,
                                      startColor.g,
                                      startColor.b,
                                      _clamp01( startColor.a * alpha));
   cairo_pattern_add_color_stop_rgba( pattern, 1.0,
                                      endColor.r,
                                      endColor.g,
                                      endColor.b,
                                      _clamp01( endColor.a * alpha));
   return( pattern);
}


static cairo_pattern_t   *_radial_gradient( CACircle circle,
                                            CGColor outerColor,
                                            CGFloat innerRadius,
                                            CGColor innerColor,
                                            CGFloat alpha)
{
   CGFloat            r0;
   CGFloat            r1;
   cairo_pattern_t    *pattern;

   r0 = innerRadius;
   r1 = circle.radius;
   if( r0 < 0.0)
      r0 = 0.0;
   if( r1 < r0)
   {
      CGFloat   tmp;

      tmp = r0;
      r0 = r1;
      r1 = tmp;
   }

   pattern = cairo_pattern_create_radial( circle.center.x, circle.center.y, r0,
                                          circle.center.x, circle.center.y, r1);
   cairo_pattern_add_color_stop_rgba( pattern, 0.0,
                                      innerColor.r,
                                      innerColor.g,
                                      innerColor.b,
                                      _clamp01( innerColor.a * alpha));
   cairo_pattern_add_color_stop_rgba( pattern, 1.0,
                                      outerColor.r,
                                      outerColor.g,
                                      outerColor.b,
                                      _clamp01( outerColor.a * alpha));
   return( pattern);
}


static cairo_pattern_t   *_box_gradient( CGRect rect,
                                         CGFloat cornerRadius,
                                         CGColor color,
                                         CGFloat feather,
                                         CGColor featherColor,
                                         CGFloat alpha)
{
   cairo_surface_t   *surface;
   cairo_pattern_t   *pattern;
   cairo_status_t    status;
   cairo_matrix_t    matrix;
   unsigned char     *data;
   int               stride;
   int               width;
   int               height;
   double            fw;
   double            fh;
   double            r;
   double            b0x;
   double            b0y;
   int               x;
   int               y;

   fw = feather;
   if( fw < 0.0)
      fw = 0.0;
   fh = fw;

   width  = (int) ceil( rect.size.width + 2.0 * fw);
   height = (int) ceil( rect.size.height + 2.0 * fh);
   if( width < 2 || height < 2)
   {
      CACircle   circle;

      circle = CACircleMake( rect.origin.x + rect.size.width * 0.5,
                             rect.origin.y + rect.size.height * 0.5,
                             fmax( rect.size.width, rect.size.height) * 0.5);
      return( _radial_gradient( circle,
                                featherColor,
                                cornerRadius,
                                color,
                                alpha));
   }

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, width, height);
   status = cairo_surface_status( surface);
   if( status != CAIRO_STATUS_SUCCESS)
   {
      cairo_surface_destroy( surface);
      return( NULL);
   }

   data = cairo_image_surface_get_data( surface);
   stride = cairo_image_surface_get_stride( surface);

   r = cornerRadius;
   if( r < 0.0)
      r = 0.0;
   if( r > rect.size.width * 0.5)
      r = rect.size.width * 0.5;
   if( r > rect.size.height * 0.5)
      r = rect.size.height * 0.5;

   b0x = rect.size.width * 0.5 - r;
   b0y = rect.size.height * 0.5 - r;
   if( b0x < 0.0)
      b0x = 0.0;
   if( b0y < 0.0)
      b0y = 0.0;

   for( y = 0; y < height; ++y)
   {
      unsigned char   *row;
      double          py;

      row = &data[ y * stride];
      py = (double) y + 0.5 - (double) height * 0.5;

      for( x = 0; x < width; ++x)
      {
         double         px;
         double         qx;
         double         qy;
         double         ox;
         double         oy;
         double         outside;
         double         inside;
         double         sd;
         double         t;
         double         rr;
         double         gg;
         double         bb;
         double         aa;
         unsigned char  a8;
         unsigned char  pr;
         unsigned char  pg;
         unsigned char  pb;

         px = (double) x + 0.5 - (double) width * 0.5;
         qx = fabs( px) - b0x;
         qy = fabs( py) - b0y;
         ox = qx > 0.0 ? qx : 0.0;
         oy = qy > 0.0 ? qy : 0.0;
         outside = sqrt( ox * ox + oy * oy);
         inside = fmin( fmax( qx, qy), 0.0);
         sd = outside + inside - r;

         if( fw > 0.0)
         {
            t = sd / fw;
            if( t < 0.0)
               t = 0.0;
            else if( t > 1.0)
               t = 1.0;
         }
         else
            t = sd > 0.0 ? 1.0 : 0.0;

         rr = color.r + (featherColor.r - color.r) * t;
         gg = color.g + (featherColor.g - color.g) * t;
         bb = color.b + (featherColor.b - color.b) * t;
         aa = _clamp01( (color.a + (featherColor.a - color.a) * t) * alpha);

         a8 = (unsigned char) (aa * 255.0 + 0.5);
         pr = (unsigned char) (_clamp01( rr) * aa * 255.0 + 0.5);
         pg = (unsigned char) (_clamp01( gg) * aa * 255.0 + 0.5);
         pb = (unsigned char) (_clamp01( bb) * aa * 255.0 + 0.5);

#if __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
         row[ x * 4 + 0] = pb;
         row[ x * 4 + 1] = pg;
         row[ x * 4 + 2] = pr;
         row[ x * 4 + 3] = a8;
#else
         row[ x * 4 + 0] = a8;
         row[ x * 4 + 1] = pr;
         row[ x * 4 + 2] = pg;
         row[ x * 4 + 3] = pb;
#endif
      }
   }

   cairo_surface_mark_dirty( surface);
   pattern = cairo_pattern_create_for_surface( surface);
   cairo_surface_destroy( surface);
   if( cairo_pattern_status( pattern) != CAIRO_STATUS_SUCCESS)
   {
      cairo_pattern_destroy( pattern);
      return( NULL);
   }

   cairo_pattern_set_extend( pattern, CAIRO_EXTEND_PAD);
   cairo_matrix_init_identity( &matrix);
   cairo_matrix_translate( &matrix, rect.origin.x - fw, rect.origin.y - fh);
   if( cairo_matrix_invert( &matrix) == CAIRO_STATUS_SUCCESS)
      cairo_pattern_set_matrix( pattern, &matrix);
   return( pattern);
}


static cairo_operator_t   _composite_to_operator( NSInteger op)
{
   switch( op)
   {
   case CGCompositeOperationSourceOver      : return( CAIRO_OPERATOR_OVER);
   case CGCompositeOperationSourceIn        : return( CAIRO_OPERATOR_IN);
   case CGCompositeOperationSourceOut       : return( CAIRO_OPERATOR_OUT);
   case CGCompositeOperationAtop            : return( CAIRO_OPERATOR_ATOP);
   case CGCompositeOperationDestinationOver : return( CAIRO_OPERATOR_DEST_OVER);
   case CGCompositeOperationDestinationIn   : return( CAIRO_OPERATOR_DEST_IN);
   case CGCompositeOperationDestinationOut  : return( CAIRO_OPERATOR_DEST_OUT);
   case CGCompositeOperationDestinationAtop : return( CAIRO_OPERATOR_DEST_ATOP);
   case CGCompositeOperationLighter         : return( CAIRO_OPERATOR_ADD);
   case CGCompositeOperationCopy            : return( CAIRO_OPERATOR_SOURCE);
   case CGCompositeOperationXOR             : return( CAIRO_OPERATOR_XOR);
   default                                  : return( CAIRO_OPERATOR_OVER);
   }
}


static cairo_operator_t   _blend_to_operator( NSUInteger src, NSUInteger dst)
{
   if( src == CGBlendFactorOne && dst == CGBlendFactorOneMinusSrcAlpha)
      return( CAIRO_OPERATOR_OVER);
   if( src == CGBlendFactorOne && dst == CGBlendFactorOne)
      return( CAIRO_OPERATOR_ADD);
   if( src == CGBlendFactorDstAlpha && dst == CGBlendFactorZero)
      return( CAIRO_OPERATOR_DEST_IN);
   if( src == CGBlendFactorZero && dst == CGBlendFactorOneMinusSrcAlpha)
      return( CAIRO_OPERATOR_DEST_OUT);
   if( src == CGBlendFactorOneMinusDstAlpha && dst == CGBlendFactorOne)
      return( CAIRO_OPERATOR_DEST_OVER);
   return( CAIRO_OPERATOR_OVER);
}


static CGFloat   _dot( CGPoint a, CGPoint b)
{
   return( a.x * b.x + a.y * b.y);
}


static CGFloat   _cross( CGPoint a, CGPoint b)
{
   return( a.x * b.y - a.y * b.x);
}


static CGFloat   _length( CGPoint v)
{
   return( sqrt( v.x * v.x + v.y * v.y));
}


static CGPoint   _normalize( CGPoint v)
{
   CGFloat   len;

   len = _length( v);
   if( len <= DBL_EPSILON)
      return( CGPointZero);
   return( CGPointMake( v.x / len, v.y / len));
}


static CGPixelSize   _pixel_size( NSInteger width, NSInteger height)
{
   CGPixelSize   size;

   memset( &size, 0, sizeof( size));
   size.width  = width;
   size.height = height;
   return( size);
}


static struct mulle_cairo_image   *
   _find_image( struct mulle_cairo_state *state,
                CGTextureID textureID,
                struct mulle_cairo_image **prevOut)
{
   struct mulle_cairo_image   *prev;
   struct mulle_cairo_image   *p;

   prev = NULL;
   for( p = state ? state->images : NULL; p; p = p->next)
   {
      if( p->texture_id == textureID)
      {
         if( prevOut)
            *prevOut = prev;
         return( p);
      }
      prev = p;
   }
   if( prevOut)
      *prevOut = NULL;
   return( NULL);
}


static CGTextureID
   _register_image( struct mulle_cairo_state *state,
                    cairo_surface_t *surface,
                    NSUInteger textureFlags)
{
   struct mulle_cairo_image   *image;
   CGTextureID                textureID;
   cairo_status_t             status;

   if( ! state || ! surface)
      return( CGTextureIDInvalid);

   status = cairo_surface_status( surface);
   if( status != CAIRO_STATUS_SUCCESS)
      return( CGTextureIDInvalid);

   image = calloc( 1, sizeof( struct mulle_cairo_image));
   if( ! image)
      return( CGTextureIDInvalid);

   textureID = state->next_texture_id++;
   if( textureID == CGTextureIDInvalid)
      textureID = state->next_texture_id++;

   image->texture_id = textureID;
   image->surface = surface;
   image->texture_flags = textureFlags;
   image->width  = cairo_image_surface_get_width( surface);
   image->height = cairo_image_surface_get_height( surface);
   image->next = state->images;
   state->images = image;
   return( textureID);
}


static void   _delete_image( struct mulle_cairo_state *state, CGTextureID textureID)
{
   struct mulle_cairo_image   *image;
   struct mulle_cairo_image   *prev;

   image = _find_image( state, textureID, &prev);
   if( ! image)
      return;

   if( prev)
      prev->next = image->next;
   else
      state->images = image->next;

   cairo_surface_destroy( image->surface);
   free( image);
}


static void
   _copy_rgba_to_surface( cairo_surface_t *surface,
                          NSInteger width,
                          NSInteger height,
                          void *data)
{
   unsigned char   *dst;
   unsigned char   *src;
   int             stride;
   NSInteger       y;
   NSInteger       x;

   if( ! surface || ! data || width <= 0 || height <= 0)
      return;

   dst = cairo_image_surface_get_data( surface);
   stride = cairo_image_surface_get_stride( surface);
   src = (unsigned char *) data;

   for( y = 0; y < height; ++y)
   {
      unsigned char   *row;

      row = &dst[ y * stride];
      for( x = 0; x < width; ++x)
      {
         unsigned char   r;
         unsigned char   g;
         unsigned char   b;
         unsigned char   a;
         unsigned char   pr;
         unsigned char   pg;
         unsigned char   pb;

         r = src[ 0];
         g = src[ 1];
         b = src[ 2];
         a = src[ 3];

         pr = (unsigned char) ((r * a + 127) / 255);
         pg = (unsigned char) ((g * a + 127) / 255);
         pb = (unsigned char) ((b * a + 127) / 255);

#if __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
         row[ 0] = pb;
         row[ 1] = pg;
         row[ 2] = pr;
         row[ 3] = a;
#else
         row[ 0] = a;
         row[ 1] = pr;
         row[ 2] = pg;
         row[ 3] = pb;
#endif
         row += 4;
         src += 4;
      }
   }
   cairo_surface_mark_dirty( surface);
}


static cairo_surface_t   *_surface_from_rgba( NSInteger width,
                                              NSInteger height,
                                              void *data)
{
   cairo_surface_t   *surface;
   cairo_status_t    status;

   if( width <= 0 || height <= 0 || ! data)
      return( NULL);

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, width, height);
   status = cairo_surface_status( surface);
   if( status != CAIRO_STATUS_SUCCESS)
   {
      cairo_surface_destroy( surface);
      return( NULL);
   }

   _copy_rgba_to_surface( surface, width, height, data);
   return( surface);
}


static cairo_status_t   _read_png_stream( void *closure,
                                          unsigned char *data,
                                          unsigned int length)
{
   struct mulle_cairo_png_stream   *stream;

   stream = (struct mulle_cairo_png_stream *) closure;
   if( ! stream || length > stream->remaining)
      return( CAIRO_STATUS_READ_ERROR);

   memcpy( data, stream->curr, length);
   stream->curr += length;
   stream->remaining -= length;
   return( CAIRO_STATUS_SUCCESS);
}


static cairo_pattern_t   *
   _image_pattern( struct mulle_cairo_state *state,
                   CGTextureID textureID,
                   CGRect rect,
                   CARotation rotation)
{
   struct mulle_cairo_image   *image;
   cairo_pattern_t            *pattern;
   cairo_matrix_t             matrix;
   double                     sx;
   double                     sy;

   if( ! state)
      return( NULL);

   image = _find_image( state, textureID, NULL);
   if( ! image || ! image->surface)
      return( NULL);

   pattern = cairo_pattern_create_for_surface( image->surface);
   if( image->texture_flags & (CGImageFlagRepeatX | CGImageFlagRepeatY))
      cairo_pattern_set_extend( pattern, CAIRO_EXTEND_REPEAT);
   else
      cairo_pattern_set_extend( pattern, CAIRO_EXTEND_PAD);

   if( image->texture_flags & CGImageFlagNearest)
      cairo_pattern_set_filter( pattern, CAIRO_FILTER_NEAREST);
   else
      cairo_pattern_set_filter( pattern, CAIRO_FILTER_BILINEAR);

   sx = (image->width > 0) ? (double) rect.size.width / (double) image->width : 1.0;
   sy = (image->height > 0) ? (double) rect.size.height / (double) image->height : 1.0;
   if( fabs( sx) <= DBL_EPSILON)
      sx = 1.0;
   if( fabs( sy) <= DBL_EPSILON)
      sy = 1.0;

   cairo_matrix_init_identity( &matrix);
   cairo_matrix_translate( &matrix, rect.origin.x, rect.origin.y);
   if( rotation != 0.0)
      cairo_matrix_rotate( &matrix, rotation);
   cairo_matrix_scale( &matrix, sx, sy);
   if( cairo_matrix_invert( &matrix) == CAIRO_STATUS_SUCCESS)
      cairo_pattern_set_matrix( pattern, &matrix);
   return( pattern);
}


static CGPoint   _compute_text_anchor( struct mulle_cairo_state *state,
                                       CGPoint point,
                                       cairo_text_extents_t *extents,
                                       cairo_font_extents_t *font_extents)
{
   CGPoint   p;

   p = point;
   if( ! state || ! extents || ! font_extents)
      return( p);

   if( state->text_align & CGTextAlignCenter)
      p.x -= extents->x_advance * 0.5;
   else if( state->text_align & CGTextAlignRight)
      p.x -= extents->x_advance;

   if( state->text_align & CGTextAlignTop)
      p.y += font_extents->ascent;
   else if( state->text_align & CGTextAlignMiddle)
      p.y += (font_extents->ascent - font_extents->descent) * 0.5;
   else if( state->text_align & CGTextAlignBottom)
      p.y -= font_extents->descent;

   return( p);
}


static size_t   _utf8_char_length( unsigned char c)
{
   if( (c & 0x80) == 0)
      return( 1);
   if( (c & 0xE0) == 0xC0)
      return( 2);
   if( (c & 0xF0) == 0xE0)
      return( 3);
   if( (c & 0xF8) == 0xF0)
      return( 4);
   return( 1);
}


static int   _is_ascii_space( char *p, size_t n)
{
   (void) n;
   return( *p == ' ' || *p == '\t');
}


static int   _is_line_break_char( char c)
{
   return( c == '\n' || c == '\r');
}


static int   _is_wrap_break_char( char c)
{
   return( c == ' ' || c == '\t' || c == '-' || c == '/');
}


static size_t   _utf8_line_break_length( char *p, size_t n)
{
   unsigned char   c0;

   if( ! p || ! n)
      return( 0);

   c0 = (unsigned char) p[ 0];
   if( _is_line_break_char( (char) c0))
   {
      if( c0 == '\r' && n > 1 && p[ 1] == '\n')
         return( 2);
      return( 1);
   }

   if( n >= 2 &&
       c0 == 0xC2 &&
       (unsigned char) p[ 1] == 0x85)   // U+0085 (NEL)
      return( 2);

   if( n >= 3 &&
       c0 == 0xE2 &&
       (unsigned char) p[ 1] == 0x80 &&
       ((unsigned char) p[ 2] == 0xA8 || (unsigned char) p[ 2] == 0xA9))  // U+2028/U+2029
      return( 3);

   return( 0);
}


static size_t   _utf8_horizontal_space_length( char *p, size_t n)
{
   if( ! p || ! n)
      return( 0);

   if( _is_ascii_space( p, n))
      return( 1);

   if( n >= 3 &&
       (unsigned char) p[ 0] == 0xE3 &&
       (unsigned char) p[ 1] == 0x80 &&
       (unsigned char) p[ 2] == 0x80)  // U+3000 ideographic space
      return( 3);

   return( 0);
}


static size_t   _utf8_wrap_break_length( char *p, size_t n)
{
   unsigned char   c0;

   if( ! p || ! n)
      return( 0);

   c0 = (unsigned char) p[ 0];
   if( _is_wrap_break_char( (char) c0))
      return( 1);

   if( n >= 3 && c0 == 0xE3 && (unsigned char) p[ 1] == 0x80 && (unsigned char) p[ 2] == 0x80)  // U+3000
      return( 3);

   if( n >= 3 && c0 == 0xE2 && (unsigned char) p[ 1] == 0x80)
   {
      unsigned char   c2;

      c2 = (unsigned char) p[ 2];
      if( c2 == 0x90 || c2 == 0x93 || c2 == 0x94)  // U+2010/U+2013/U+2014
         return( 3);
   }

   if( n >= 3 && c0 == 0xEF && (unsigned char) p[ 1] == 0xBC && (unsigned char) p[ 2] == 0x8F)  // U+FF0F
      return( 3);

   return( 0);
}


static void   _apply_text_antialias( void *ctx)
{
   struct mulle_cairo_state   *state;
   cairo_font_options_t       *options;

   (void) ctx;
   state = _state( CR);
   if( ! state)
      return;

   options = cairo_font_options_create();
   cairo_font_options_set_antialias( options, state->text_antialias);
   cairo_set_font_options( CR, options);
   cairo_font_options_destroy( options);
}


static struct mulle_cairo_font   *_find_font_by_id( struct mulle_cairo_state *state, CGFontID fontID)
{
   struct mulle_cairo_font   *font;

   for( font = state ? state->fonts : NULL; font; font = font->next)
      if( font->font_id == fontID)
         return( font);
   return( NULL);
}


static struct mulle_cairo_font   *_find_font_by_name( struct mulle_cairo_state *state, char *name)
{
   struct mulle_cairo_font   *font;

   if( ! name)
      return( NULL);
   for( font = state ? state->fonts : NULL; font; font = font->next)
      if( font->name && ! strcmp( font->name, name))
         return( font);
   return( NULL);
}


//
// Per glyph font selection
//
// One face rarely has every character of a string: a Latin face has no emoji,
// an icon face no letters. So the text functions no longer pick one face for
// the whole string. They walk it in runs, and each run is drawn with the first
// face that has a glyph for its characters: the selected font, then the fonts
// added to it with addFallbackFont, in order.
//

static uint32_t   _utf8_decode( char *p, size_t length, size_t *consumed)
{
   unsigned char   c;
   unsigned char   b;
   uint32_t        value;
   size_t          i;
   size_t          j;

   *consumed = 1;
   if( ! p || ! length)
      return( 0);

   c = (unsigned char) *p;
   if( ! (c & 0x80))
      return( c);

   if( (c & 0xe0) == 0xc0)
   {
      value = c & 0x1f;
      i     = 1;
   }
   else
      if( (c & 0xf0) == 0xe0)
      {
         value = c & 0x0f;
         i     = 2;
      }
      else
         if( (c & 0xf8) == 0xf0)
         {
            value = c & 0x07;
            i     = 3;
         }
         else
            return( 0xfffd);   // stray continuation byte

   if( i >= length)
      return( 0xfffd);

   for( j = 1; j <= i; ++j)
   {
      b = (unsigned char) p[ j];
      if( (b & 0xc0) != 0x80)
         return( 0xfffd);
      value = (value << 6) | (b & 0x3f);
   }
   *consumed = i + 1;
   return( value);
}


static int   _font_covers_char( struct mulle_cairo_font *font, uint32_t c)
{
#if defined( CAIRO_HAS_FT_FONT)
   if( font && font->ft_face)
      return( FT_Get_Char_Index( font->ft_face, c) != 0);
#endif
   //
   // A font without a FreeType face can not be asked, so it is trusted with
   // everything. That is the toy font API, which resolves glyphs itself.
   //
   return( 1);
}


static struct mulle_cairo_font   *
   _font_for_char( struct mulle_cairo_font *base,
                   char *p,
                   size_t length)
{
   struct mulle_cairo_font_fallback   *fallback;
   struct mulle_cairo_font            *font;
   uint32_t                           c;
   size_t                             consumed;

   c = _utf8_decode( p, length, &consumed);
   if( _font_covers_char( base, c))
      return( base);

   for( fallback = base ? base->fallbacks : NULL; fallback; fallback = fallback->next)
   {
      font = _find_font_by_id( _font_state(), fallback->font_id);
      if( font && _font_covers_char( font, c))
         return( font);
   }
   return( base);
}


//
// Returns the face of the run that starts at *cursor and moves the cursor past
// it. A run ends where the next character needs a different face.
//
static struct mulle_cairo_font   *
   _next_text_run( struct mulle_cairo_font *base,
                   char **cursor,
                   char *end,
                   size_t *run_length)
{
   struct mulle_cairo_font   *font;
   char                      *p;
   char                      *run_start;
   size_t                    char_len;

   *run_length = 0;
   p           = *cursor;
   if( ! p || p >= end)
      return( NULL);

   run_start = p;
   font      = _font_for_char( base, p, (size_t) (end - p));
   while( p < end)
   {
      char_len = _utf8_char_length( (unsigned char) *p);
      if( char_len > (size_t) (end - p))
         char_len = (size_t) (end - p);
      if( _font_for_char( base, p, char_len) != font)
         break;
      p += char_len;
   }

   *cursor     = p;
   *run_length = (size_t) (p - run_start);
   return( font);
}


static int
   _has_font_fallback( struct mulle_cairo_font *font,
                       CGFontID fallbackID)
{
   struct mulle_cairo_font_fallback   *p;

   for( p = font ? font->fallbacks : NULL; p; p = p->next)
      if( p->font_id == fallbackID)
         return( 1);
   return( 0);
}


static int
   _append_font_fallback( struct mulle_cairo_font *font,
                          CGFontID fallbackID)
{
   struct mulle_cairo_font_fallback   *p;
   struct mulle_cairo_font_fallback   *entry;

   if( ! font || fallbackID == CGFontIDInvalid)
      return( 0);
   if( _has_font_fallback( font, fallbackID))
      return( 1);

   entry = calloc( 1, sizeof( struct mulle_cairo_font_fallback));
   if( ! entry)
      return( 0);
   entry->font_id = fallbackID;

   if( ! font->fallbacks)
   {
      font->fallbacks = entry;
      return( 1);
   }

   for( p = font->fallbacks; p->next; p = p->next)
      ;
   p->next = entry;
   return( 1);
}


static void   _clear_font_fallbacks( struct mulle_cairo_font *font)
{
   struct mulle_cairo_font_fallback   *p;
   struct mulle_cairo_font_fallback   *next;

   if( ! font)
      return;

   for( p = font->fallbacks; p; p = next)
   {
      next = p->next;
      free( p);
   }
   font->fallbacks = NULL;
}


//
// Makes `font` the face the next cairo text call draws with. NULL leaves the
// current face alone, which is what happens when the context has no state.
//
static void   _select_font( void *ctx, struct mulle_cairo_font *font)
{
   struct mulle_cairo_state   *state;

   if( ! font)
      return;

   if( font->name && *font->name)
      cairo_select_font_face( CR,
                              font->name,
                              CAIRO_FONT_SLANT_NORMAL,
                              CAIRO_FONT_WEIGHT_NORMAL);
#if defined( CAIRO_HAS_FT_FONT)
   if( font->cairo_font_face)
      cairo_set_font_face( CR, font->cairo_font_face);
#endif
   state = _state( CR);
   if( state)
      cairo_set_font_size( CR, state->font_size);
   _apply_text_antialias( ctx);
}


//
// Measures a string the way _text draws it: run by run, with the face each run
// landed on. x_advance is the total advance, bearing and size describe the ink
// of all runs together, as if they had been drawn one after the other. The
// context is left with the face of the last run selected.
//
static void   _text_runs_extents( void *ctx,
                                  struct mulle_cairo_font *base,
                                  char *s,
                                  size_t n,
                                  cairo_text_extents_t *extents)
{
   cairo_text_extents_t      ext;
   struct mulle_cairo_font   *font;
   char                      stack_buffer[ 128];
   char                      *tmp;
   char                      *p;
   char                      *end;
   size_t                    run_length;
   double                    x;
   double                    xmin;
   double                    xmax;
   double                    ymin;
   double                    ymax;

   memset( extents, 0, sizeof( *extents));
   memset( &ext, 0, sizeof( ext));
   if( ! s || ! n)
      return;

   tmp = (n < sizeof( stack_buffer)) ? stack_buffer : malloc( n + 1);
   if( ! tmp)
      return;

   p    = s;
   end  = &s[ n];
   x    = 0.0;
   xmin = 0.0;
   xmax = 0.0;
   ymin = 0.0;
   ymax = 0.0;

   while( p < end)
   {
      font = _next_text_run( base, &p, end, &run_length);
      if( ! run_length)
         break;
      memcpy( tmp, p - run_length, run_length);
      tmp[ run_length] = 0;

      _select_font( ctx, font);
      cairo_text_extents( CR, tmp, &ext);

      if( ext.width > 0.0 || ext.height > 0.0)
      {
         if( x + ext.x_bearing < xmin)
            xmin = x + ext.x_bearing;
         if( x + ext.x_bearing + ext.width > xmax)
            xmax = x + ext.x_bearing + ext.width;
         if( ext.y_bearing < ymin)
            ymin = ext.y_bearing;
         if( ext.y_bearing + ext.height > ymax)
            ymax = ext.y_bearing + ext.height;
      }
      x += ext.x_advance;
   }

   if( tmp != stack_buffer)
      free( tmp);

   extents->x_advance = x;
   extents->x_bearing = xmin;
   extents->width     = xmax - xmin;
   extents->y_bearing = ymin;
   extents->height    = ymax - ymin;
}


static CGFontID   _register_font( struct mulle_cairo_state *state, char *name, char *filename)
{
   struct mulle_cairo_font   *font;
   CGFontID                  id;

   if( ! state || ! name || ! *name)
      return( CGFontIDInvalid);

   font = _find_font_by_name( state, name);
   if( font)
      return( font->font_id);

   font = calloc( 1, sizeof( struct mulle_cairo_font));
   if( ! font)
      return( CGFontIDInvalid);

   font->name = _strdup0( name);
   font->filename = filename ? _strdup0( filename) : NULL;
   if( ! font->name || (filename && ! font->filename))
   {
      free( font->name);
      free( font->filename);
      free( font);
      return( CGFontIDInvalid);
   }

   id = ++state->next_font_id;
   if( id == CGFontIDInvalid)
      id = ++state->next_font_id;

   font->font_id = id;
   font->next = state->fonts;
   state->fonts = font;
   return( id);
}


#if defined( CAIRO_HAS_FT_FONT)
static int   _attach_font_face_from_file( struct mulle_cairo_state *state,
                                          struct mulle_cairo_font *font)
{
   cairo_status_t      status;

   if( ! state || ! font || ! font->filename || ! *font->filename)
      return( 0);
   if( ! _ensure_ft_library( state))
      return( 0);
   if( FT_New_Face( state->ft_library, font->filename, 0, &font->ft_face))
      return( 0);
   font->cairo_font_face = cairo_ft_font_face_create_for_ft_face( font->ft_face, 0);
   status = cairo_font_face_status( font->cairo_font_face);
   if( status != CAIRO_STATUS_SUCCESS)
   {
      cairo_font_face_destroy( font->cairo_font_face);
      font->cairo_font_face = NULL;
      FT_Done_Face( font->ft_face);
      font->ft_face = NULL;
      return( 0);
   }
   return( 1);
}


static int   _attach_font_face_from_memory( struct mulle_cairo_state *state,
                                            struct mulle_cairo_font *font,
                                            void *data,
                                            size_t length,
                                            int free_data)
{
   cairo_status_t      status;
   void                *storage;

   if( ! state || ! font || ! data || ! length)
      return( 0);
   if( ! _ensure_ft_library( state))
      return( 0);

   if( free_data)
   {
      storage = data;
      font->owns_font_data = 1;
   }
   else
   {
      storage = malloc( length);
      if( ! storage)
         return( 0);
      memcpy( storage, data, length);
      font->owns_font_data = 1;
   }

   if( FT_New_Memory_Face( state->ft_library,
                           (const FT_Byte *) storage,
                           (FT_Long) length,
                           0,
                           &font->ft_face))
   {
      if( font->owns_font_data)
         free( storage);
      font->owns_font_data = 0;
      return( 0);
   }

   font->font_data = storage;
   font->font_data_length = length;
   font->cairo_font_face = cairo_ft_font_face_create_for_ft_face( font->ft_face, 0);
   status = cairo_font_face_status( font->cairo_font_face);
   if( status != CAIRO_STATUS_SUCCESS)
   {
      cairo_font_face_destroy( font->cairo_font_face);
      font->cairo_font_face = NULL;
      FT_Done_Face( font->ft_face);
      font->ft_face = NULL;
      if( font->owns_font_data && font->font_data)
         free( font->font_data);
      font->font_data = NULL;
      font->font_data_length = 0;
      font->owns_font_data = 0;
      return( 0);
   }
   return( 1);
}
#endif


//
// Frame management (3 functions)
//

static void _beginFrame(void *ctx, CGSize windowSize, CGFloat devicePixelRatio)
{
   (void) devicePixelRatio;
   // Cairo doesn't have explicit frame management like NanoVG
   // We just save state
   _push_save( ctx);
   
   // Set up clipping to window bounds
   cairo_rectangle(CR, 0, 0, windowSize.width, windowSize.height);
   cairo_clip(CR);
}

static void _cancelFrame(void *ctx)
{
   _pop_save( ctx);
}

static void _endFrame(void *ctx)
{
   // Restore and flush
   _pop_save( ctx);
   cairo_surface_t *surface = cairo_get_target(CR);
   cairo_surface_flush(surface);
}

//
// State management (3 functions)
//

static void _save(void *ctx)
{
   _push_save( ctx);
}

static void _restore(void *ctx)
{
   _pop_save( ctx);
}static void   _reset(void *ctx)
{
   struct mulle_cairo_state   *state;

   // Reset to initial state
   // This is tricky in Cairo - we'd need to restore to the initial save
   // For now, just identity matrix and reset clip
   cairo_identity_matrix(CR);
   cairo_reset_clip(CR);
   cairo_new_path(CR);

   state = _state( CR);
   if( ! state)
      return;

   _release_clip_paths( state->clip_paths);
   state->clip_paths  = NULL;
   state->has_scissor = 0;
}


//
// Composite operations
//

static void   _globalCompositeOperation( void *ctx, NSInteger op)
{
   cairo_set_operator( CR, _composite_to_operator( op));
}


static void   _globalCompositeBlendFunc( void *ctx, NSUInteger src, NSUInteger dst)
{
   cairo_set_operator( CR, _blend_to_operator( src, dst));
}


static void   _globalCompositeBlendFuncSeparate( void *ctx,
                                                 NSUInteger srcRGB,
                                                 NSUInteger dstRGB,
                                                 NSUInteger srcAlpha,
                                                 NSUInteger dstAlpha)
{
   (void) srcAlpha;
   (void) dstAlpha;
   cairo_set_operator( CR, _blend_to_operator( srcRGB, dstRGB));
}

//
// Transform operations
//

static void _resetTransform( void *ctx)
{
   cairo_identity_matrix( CR);
}


static void _transform( void *ctx, CGAffineTransform *xform)
{
   cairo_matrix_t   m;

   if( ! xform)
      return;

   m.xx = xform->a;
   m.yx = xform->b;
   m.xy = xform->c;
   m.yy = xform->d;
   m.x0 = xform->tx;
   m.y0 = xform->ty;

   cairo_transform( CR, &m);
}


static CGAffineTransform   _currentTransform( void *ctx)
{
   cairo_matrix_t      m;
   CGAffineTransform   t;

   cairo_get_matrix( CR, &m);
   t = (CGAffineTransform)
   {
      .a  = m.xx,
      .b  = m.yx,
      .c  = m.xy,
      .d  = m.yy,
      .tx = m.x0,
      .ty = m.y0
   };
   return( t);
}


static void _translate(void *ctx, CGPoint p)
{
   cairo_translate( CR, p.x, p.y);
}


static void _rotate(void *ctx, CARotation rotation)
{
   cairo_rotate( CR, rotation);
}


static void _scale(void *ctx, CGVector v)
{
   cairo_scale( CR, v.dx, v.dy);
}


static void _skewX(void *ctx, CAAngle angle)
{
   cairo_matrix_t   m;

   cairo_matrix_init_identity( &m);
   m.xy = tan( angle);
   cairo_transform( CR, &m);
}


static void _skewY(void *ctx, CAAngle angle)
{
   cairo_matrix_t   m;

   cairo_matrix_init_identity( &m);
   m.yx = tan( angle);
   cairo_transform( CR, &m);
}


//
// Image operations
//

static CGTextureID   _createImage( void *ctx, char *filename, NSUInteger textureFlags)
{
   cairo_surface_t             *surface;
   struct mulle_cairo_state    *state;

   if( ! filename || ! *filename)
      return( CGTextureIDInvalid);

   surface = cairo_image_surface_create_from_png( filename);
   if( cairo_surface_status( surface) != CAIRO_STATUS_SUCCESS)
   {
      cairo_surface_destroy( surface);
      return( CGTextureIDInvalid);
   }

   state = _state( CR);
   return( _register_image( state, surface, textureFlags));
}


static CGTextureID   _createImageMem( void *ctx, NSInteger textureFlags, void *data, size_t ndata)
{
   struct mulle_cairo_png_stream   stream;
   cairo_surface_t                 *surface;
   struct mulle_cairo_state        *state;

   if( ! data || ! ndata)
      return( CGTextureIDInvalid);

   stream.curr = (unsigned char *) data;
   stream.remaining = ndata;
   surface = cairo_image_surface_create_from_png_stream( _read_png_stream, &stream);
   if( cairo_surface_status( surface) != CAIRO_STATUS_SUCCESS)
   {
      cairo_surface_destroy( surface);
      return( CGTextureIDInvalid);
   }

   state = _state( CR);
   return( _register_image( state, surface, textureFlags));
}


static CGTextureID   _createImageRGBA( void *ctx,
                                       NSInteger width,
                                       NSInteger height,
                                       NSUInteger textureFlags,
                                       void *data)
{
   cairo_surface_t             *surface;
   struct mulle_cairo_state    *state;

   surface = _surface_from_rgba( width, height, data);
   if( ! surface)
      return( CGTextureIDInvalid);

   state = _state( CR);
   return( _register_image( state, surface, textureFlags));
}


static void   _updateImage( void *ctx, CGTextureID image, void *data)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_image   *entry;

   if( image == CGTextureIDInvalid || ! data)
      return;

   state = _state( CR);
   entry = _find_image( state, image, NULL);
   if( ! entry || ! entry->surface)
      return;

   _copy_rgba_to_surface( entry->surface, entry->width, entry->height, data);
}


static CGPixelSize   _imageSize( void *ctx, CGTextureID image)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_image   *entry;

   if( image == CGTextureIDInvalid)
      return( _pixel_size( 0, 0));

   state = _state( CR);
   entry = _find_image( state, image, NULL);
   if( ! entry)
      return( _pixel_size( 0, 0));

   return( _pixel_size( entry->width, entry->height));
}


static void   _deleteImage( void *ctx, CGTextureID image)
{
   struct mulle_cairo_state   *state;

   if( image == CGTextureIDInvalid)
      return;

   state = _state( CR);
   _delete_image( state, image);
}

//
// Path operations
//

static void   _beginPath( void *ctx)
{
   cairo_new_path( CR);
}


static void   _moveTo( void *ctx, CGPoint point)
{
   cairo_move_to( CR, point.x, point.y);
}


static void   _lineTo( void *ctx, CGPoint point)
{
   cairo_line_to( CR, point.x, point.y);
}


static void   _bezierTo( void *ctx, CGPoint c1, CGPoint c2, CGPoint p)
{
   cairo_curve_to( CR, c1.x, c1.y, c2.x, c2.y, p.x, p.y);
}


static void   _quadTo( void *ctx, CGPoint control, CGPoint point)
{
   double   x0, y0;
   double   c0x, c0y;
   double   c1x, c1y;

   cairo_get_current_point( CR, &x0, &y0);

   c0x = x0 + (2.0/3.0) * (control.x - x0);
   c0y = y0 + (2.0/3.0) * (control.y - y0);
   c1x = point.x + (2.0/3.0) * (control.x - point.x);
   c1y = point.y + (2.0/3.0) * (control.y - point.y);

   cairo_curve_to( CR, c0x, c0y, c1x, c1y, point.x, point.y);
}


static void   _arcTo( void *ctx, CGPoint t1, CGPoint t2, CGFloat radius)
{
   double       x0;
   double       y0;
   CGPoint      p0;
   CGPoint      v1;
   CGPoint      v2;
   CGPoint      n1;
   CGPoint      n2;
   CGPoint      tangent_start;
   CGPoint      tangent_end;
   CGPoint      bisector;
   CGPoint      center;
   CGFloat      len1;
   CGFloat      len2;
   CGFloat      dot;
   CGFloat      angle;
   CGFloat      dist;
   CGFloat      center_dist;
   CGFloat      start_angle;
   CGFloat      end_angle;

   if( radius <= 0.0)
   {
      cairo_line_to( CR, t1.x, t1.y);
      return;
   }

   if( ! cairo_has_current_point( CR))
   {
      cairo_move_to( CR, t1.x, t1.y);
      return;
   }

   cairo_get_current_point( CR, &x0, &y0);
   p0 = CGPointMake( x0, y0);
   if( (fabs( p0.x - t1.x) <= DBL_EPSILON && fabs( p0.y - t1.y) <= DBL_EPSILON) ||
       (fabs( t1.x - t2.x) <= DBL_EPSILON && fabs( t1.y - t2.y) <= DBL_EPSILON))
   {
      cairo_line_to( CR, t1.x, t1.y);
      return;
   }

   v1 = CGPointMake( p0.x - t1.x, p0.y - t1.y);
   v2 = CGPointMake( t2.x - t1.x, t2.y - t1.y);
   len1 = _length( v1);
   len2 = _length( v2);
   if( len1 <= DBL_EPSILON || len2 <= DBL_EPSILON)
   {
      cairo_line_to( CR, t1.x, t1.y);
      return;
   }

   n1 = _normalize( v1);
   n2 = _normalize( v2);
   dot = _dot( n1, n2);
   if( dot > 1.0)
      dot = 1.0;
   else if( dot < -1.0)
      dot = -1.0;

   angle = acos( dot);
   if( angle <= DBL_EPSILON || fabs( M_PI - angle) <= DBL_EPSILON)
   {
      cairo_line_to( CR, t1.x, t1.y);
      return;
   }

   dist = radius / tan( angle * 0.5);
   if( dist > len1)
      dist = len1;
   if( dist > len2)
      dist = len2;

   tangent_start = CGPointMake( t1.x + n1.x * dist, t1.y + n1.y * dist);
   tangent_end   = CGPointMake( t1.x + n2.x * dist, t1.y + n2.y * dist);
   bisector      = _normalize( CGPointMake( n1.x + n2.x, n1.y + n2.y));
   if( fabs( bisector.x) <= DBL_EPSILON && fabs( bisector.y) <= DBL_EPSILON)
   {
      cairo_line_to( CR, t1.x, t1.y);
      return;
   }

   center_dist = radius / sin( angle * 0.5);
   center = CGPointMake( t1.x + bisector.x * center_dist,
                         t1.y + bisector.y * center_dist);

   start_angle = atan2( tangent_start.y - center.y, tangent_start.x - center.x);
   end_angle   = atan2( tangent_end.y - center.y, tangent_end.x - center.x);

   cairo_line_to( CR, tangent_start.x, tangent_start.y);
   if( _cross( n1, n2) < 0.0)
      cairo_arc_negative( CR, center.x, center.y, radius, start_angle, end_angle);
   else
      cairo_arc( CR, center.x, center.y, radius, start_angle, end_angle);
}


static void   _closePath( void *ctx)
{
   cairo_close_path( CR);
}


static void   _pathWinding( void *ctx, CGPathFillStyle style)
{
   cairo_set_fill_rule( CR,
                        style == CGPathFillStyleHole
                        ? CAIRO_FILL_RULE_EVEN_ODD
                        : CAIRO_FILL_RULE_WINDING);
}

//
// Shape operations
//

static void   _rect( void *ctx, CGRect rect)
{
   cairo_rectangle( CR, rect.origin.x, rect.origin.y, rect.size.width, rect.size.height);
}


static void   _roundedRect( void *ctx, CGRect rect, CGFloat r)
{
   double   x = rect.origin.x;
   double   y = rect.origin.y;
   double   w = rect.size.width;
   double   h = rect.size.height;
   double   rr = r;

   if( rr < 0)
      rr = 0;
   if( rr > fmin( w, h) / 2.0)
      rr = fmin( w, h) / 2.0;

   if( rr <= 0.0)
   {
      _rect( ctx, rect);
      return;
   }

   cairo_new_sub_path( CR);
   cairo_arc( CR, x + w - rr, y + rr,     rr, -M_PI_2, 0);          // top-right
   cairo_arc( CR, x + w - rr, y + h - rr, rr, 0,        M_PI_2);    // bottom-right
   cairo_arc( CR, x + rr,     y + h - rr, rr, M_PI_2,   M_PI);      // bottom-left
   cairo_arc( CR, x + rr,     y + rr,     rr, M_PI,     3 * M_PI_2);// top-left
   cairo_close_path( CR);
}


static void   _roundedRectVarying( void *ctx, CGRect rect, struct MulleCornerInsets insets)
{
   // Simplify: use average radius
   CGFloat   avg = (insets.topLeft + insets.topRight + insets.bottomLeft + insets.bottomRight) / 4.0;
   _roundedRect( ctx, rect, avg);
}


static void   _ellipse( void *ctx, CGPoint center, CGFloat rx, CGFloat ry)
{
   if( rx <= 0.0 || ry <= 0.0)
      return;

   cairo_save( CR);
   cairo_translate( CR, center.x, center.y);
   cairo_scale( CR, rx, ry);
   cairo_arc( CR, 0, 0, 1.0, 0, 2 * M_PI);
   cairo_restore( CR);
}


static void   _arc( void *ctx, CACircle circle, CAAngle angle, CARotation rotation)
{
   cairo_arc( CR, circle.center.x, circle.center.y, circle.radius, angle, angle + rotation);
}


static void   _arcRadians( void *ctx, CACircle circle, CGFloat r1, CGFloat r2, CARotationDirection dir)
{
   if( dir == CARotationDirectionCounterClockWise)
      cairo_arc( CR, circle.center.x, circle.center.y, circle.radius, r1, r2);
   else
      cairo_arc_negative( CR, circle.center.x, circle.center.y, circle.radius, r1, r2);
}


static void   _fill(void *ctx)
{
   _set_fill_source( ctx);
   cairo_fill( CR);
}


static void   _stroke(void *ctx)
{
   _set_stroke_source( ctx);
   cairo_stroke( CR);
}

//
// Render style
//

static void   _fillColor( void *ctx, CGColor color)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;

   state->fill_color = color;
   _replace_pattern( &state->fill_pattern, NULL);
}


static void   _strokeColor( void *ctx, CGColor color)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;

   state->stroke_color = color;
   _replace_pattern( &state->stroke_pattern, NULL);
}


static void   _bezierTessellation( void *ctx, CGTessellation mode)
{
   (void) ctx;
   (void) mode;
}


static void   _miterLimit( void *ctx, CGFloat limit)
{
   cairo_set_miter_limit( CR, limit);
}


static void   _strokeWidth( void *ctx, CGFloat size)
{
   cairo_set_line_width( CR, size);
}


static void   _lineCap( void *ctx, NSInteger cap)
{
   cairo_line_cap_t  c = CAIRO_LINE_CAP_BUTT;

   switch( cap)
   {
   case CGLineCapRound  : c = CAIRO_LINE_CAP_ROUND; break;
   case CGLineCapSquare : c = CAIRO_LINE_CAP_SQUARE; break;
   case CGLineCapBevel  : c = CAIRO_LINE_CAP_BUTT; break;
   case CGLineCapMiter  : c = CAIRO_LINE_CAP_BUTT; break;
   default              : c = CAIRO_LINE_CAP_BUTT; break;
   }
   cairo_set_line_cap( CR, c);
}


static void   _lineJoin( void *ctx, NSInteger join)
{
   cairo_line_join_t  j = CAIRO_LINE_JOIN_MITER;

   switch( join)
   {
   case CGLineCapRound : j = CAIRO_LINE_JOIN_ROUND; break;
   case CGLineCapBevel : j = CAIRO_LINE_JOIN_BEVEL; break;
   case CGLineCapMiter : j = CAIRO_LINE_JOIN_MITER; break;
   default             : j = CAIRO_LINE_JOIN_MITER; break;
   }
   cairo_set_line_join( CR, j);
}


static void   _globalAlpha( void *ctx, CGFloat alpha)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;

   state->global_alpha = _clamp01( alpha);
}


static void   _shapeAntiAlias( void *ctx, BOOL enable)
{
   cairo_set_antialias( CR, enable ? CAIRO_ANTIALIAS_DEFAULT : CAIRO_ANTIALIAS_NONE);
}


//
// Scissor operations
//

//
// Cairo clips to the current path directly, but a clip can not be taken back:
// the only handle is the gstate, and cairo_reset_clip (which the scissor
// functions and reset need) would throw the path clip away with the scissor.
// The state therefore tracks the scissor rect and a device space copy of every
// path clip, and rebuilds the clip whenever one of the two changes. save and
// restore ride on cairo_save/cairo_restore, the clip list is reference counted
// along with them.
//

static void   _retain_clip_paths( struct mulle_cairo_clip_path *paths)
{
   for( ; paths; paths = paths->next)
      ++paths->refs;
}


static void   _release_clip_paths( struct mulle_cairo_clip_path *paths)
{
   struct mulle_cairo_clip_path   *next;

   for( ; paths; paths = next)
   {
      next = paths->next;
      if( --paths->refs > 0)
         break;   // the rest of the list is shared with a snapshot
      cairo_path_destroy( paths->path);
      free( paths);
   }
}


//
// A cairo path is in user space, so replaying it after a CTM change would clip
// the wrong area. The copy is converted to device space once, at clip time.
//
static cairo_path_t   *_copy_device_path( cairo_t *cr)
{
   cairo_path_t         *path;
   cairo_path_data_t    *data;
   int                  i;
   int                  j;

   path = cairo_copy_path_flat( cr);
   if( ! path)
      return( NULL);
   if( path->status != CAIRO_STATUS_SUCCESS)
   {
      cairo_path_destroy( path);
      return( NULL);
   }

   data = path->data;
   for( i = 0; i < path->num_data; i += data[ i].header.length)
   {
      switch( data[ i].header.type)
      {
      case CAIRO_PATH_MOVE_TO :
      case CAIRO_PATH_LINE_TO :
         cairo_user_to_device( cr, &data[ i + 1].point.x, &data[ i + 1].point.y);
         break;

      case CAIRO_PATH_CURVE_TO :
         for( j = 1; j <= 3; j++)
            cairo_user_to_device( cr, &data[ i + j].point.x, &data[ i + j].point.y);
         break;

      default :
         break;
      }
   }
   return( path);
}


static void   _append_path( cairo_t *cr, cairo_path_t *path)
{
   cairo_path_data_t   *data;
   int                 i;

   data = path->data;
   for( i = 0; i < path->num_data; i += data[ i].header.length)
   {
      switch( data[ i].header.type)
      {
      case CAIRO_PATH_MOVE_TO :
         cairo_move_to( cr, data[ i + 1].point.x, data[ i + 1].point.y);
         break;

      case CAIRO_PATH_LINE_TO :
         cairo_line_to( cr, data[ i + 1].point.x, data[ i + 1].point.y);
         break;

      case CAIRO_PATH_CURVE_TO :
         cairo_curve_to( cr, data[ i + 1].point.x, data[ i + 1].point.y,
                             data[ i + 2].point.x, data[ i + 2].point.y,
                             data[ i + 3].point.x, data[ i + 3].point.y);
         break;

      case CAIRO_PATH_CLOSE_PATH :
         cairo_close_path( cr);
         break;
      }
   }
}


static CGRect   _rect_intersection( CGRect a, CGRect b)
{
   CGFloat   x0;
   CGFloat   y0;
   CGFloat   x1;
   CGFloat   y1;

   x0 = a.origin.x > b.origin.x ? a.origin.x : b.origin.x;
   y0 = a.origin.y > b.origin.y ? a.origin.y : b.origin.y;
   x1 = a.origin.x + a.size.width  < b.origin.x + b.size.width
      ? a.origin.x + a.size.width  : b.origin.x + b.size.width;
   y1 = a.origin.y + a.size.height < b.origin.y + b.size.height
      ? a.origin.y + a.size.height : b.origin.y + b.size.height;

   if( x1 <= x0 || y1 <= y0)
      return( CGRectMake( x0, y0, 0.0, 0.0));
   return( CGRectMake( x0, y0, x1 - x0, y1 - y0));
}


//
// Rebuilds the cairo clip from the tracked scissor and the tracked path clips.
// The pending user path is saved across the rebuild, so that changing the
// scissor does not eat a half built path.
//
static void   _rebuild_clip( void *ctx)
{
   struct mulle_cairo_state         *state;
   struct mulle_cairo_clip_path     *entry;
   cairo_path_t                     *pending;
   cairo_matrix_t                   matrix;

   state = _state( CR);
   if( ! state)
      return;

   pending = cairo_copy_path( CR);
   if( pending && pending->status != CAIRO_STATUS_SUCCESS)
   {
      cairo_path_destroy( pending);
      pending = NULL;
   }

   cairo_reset_clip( CR);
   cairo_new_path( CR);

   if( state->has_scissor)
   {
      cairo_rectangle( CR, state->scissor.origin.x,
                           state->scissor.origin.y,
                           state->scissor.size.width,
                           state->scissor.size.height);
      cairo_clip( CR);
   }

   if( state->clip_paths)
   {
      cairo_get_matrix( CR, &matrix);
      cairo_identity_matrix( CR);
      for( entry = state->clip_paths; entry; entry = entry->next)
      {
         _append_path( CR, entry->path);
         cairo_clip( CR);
      }
      cairo_set_matrix( CR, &matrix);
   }

   if( pending)
   {
      _append_path( CR, pending);
      cairo_path_destroy( pending);
   }
}


static void   _scissor( void *ctx, CGRect rect)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
   {
      cairo_reset_clip( CR);
      cairo_rectangle( CR, rect.origin.x, rect.origin.y, rect.size.width, rect.size.height);
      cairo_clip( CR);
      return;
   }

   state->scissor     = rect;
   state->has_scissor = 1;
   _rebuild_clip( ctx);
}


static void   _intersectScissor( void *ctx, CGRect rect)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
   {
      cairo_rectangle( CR, rect.origin.x, rect.origin.y, rect.size.width, rect.size.height);
      cairo_clip( CR);
      return;
   }

   state->scissor     = state->has_scissor ? _rect_intersection( state->scissor, rect)
                                           : rect;
   state->has_scissor = 1;
   _rebuild_clip( ctx);
}


static void   _resetScissor( void *ctx)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
   {
      cairo_reset_clip( CR);
      return;
   }

   state->has_scissor = 0;
   _rebuild_clip( ctx);
}


//
// Clips to the current path, which is preserved, so that a fill or stroke can
// follow the clip, the way nvgClipPath does.
//
static void   _clip( void *ctx)
{
   struct mulle_cairo_state         *state;
   struct mulle_cairo_clip_path     *entry;
   cairo_path_t                     *path;

   path = _copy_device_path( CR);
   if( ! path)
      return;

   cairo_clip_preserve( CR);

   state = _state( CR);
   if( ! state)
   {
      // without state there is no way to rebuild the clip later
      cairo_path_destroy( path);
      return;
   }

   entry = calloc( 1, sizeof( *entry));
   if( ! entry)
   {
      cairo_path_destroy( path);
      return;
   }

   entry->path = path;
   entry->refs = 1;
   entry->next = state->clip_paths;
   state->clip_paths = entry;
}


static void   _resetClip( void *ctx)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
   {
      cairo_reset_clip( CR);
      return;
   }

   _release_clip_paths( state->clip_paths);
   state->clip_paths = NULL;
   _rebuild_clip( ctx);
}


//
// Path helper currently pending dedicated CGPath->Cairo conversion.
//

static void   _addCGPath( void *ctx, struct CGPath *path)
{
   unsigned int           n;
   float                  *f;
   float                  *sentinel;
   float                  x;
   float                  y;
   float                  x1;
   float                  y1;
   float                  x2;
   float                  y2;
   int                    cmd;
   CGPoint                current_point;
   CGPoint                start_point;
   CACircle               circle;
   CAAngle                start_angle;
   CAAngle                end_angle;
   CARotationDirection    rotation_dir;

   if( ! path)
      return;

   current_point.x = -INFINITY;
   current_point.y = -INFINITY;
   start_point.x = +INFINITY;
   start_point.y = -INFINITY;

   n = _mulle_floatarray_get_count( &path->_floats);
   f = _mulle_floatarray_get_floats( &path->_floats);
   sentinel = &f[ n];

   while( f < sentinel)
   {
      cmd = (int) *f++;
      switch( cmd)
      {
      case CGPathMoveCommand :
         x = *f++;
         y = *f++;
         cairo_move_to( CR, x, y);
         start_point = CGPointMake( x, y);
         break;

      case CGPathLineCommand :
         x = *f++;
         y = *f++;
         cairo_line_to( CR, x, y);
         break;

      case CGPathBezierCommand :
         x1 = *f++;
         y1 = *f++;
         x2 = *f++;
         y2 = *f++;
         x  = *f++;
         y  = *f++;
         cairo_curve_to( CR, x1, y1, x2, y2, x, y);
         break;

      case CGPathQuadCommand :
      {
         double   x0;
         double   y0;
         double   c0x;
         double   c0y;
         double   c1x;
         double   c1y;

         x1 = *f++;
         y1 = *f++;
         x  = *f++;
         y  = *f++;

         if( ! cairo_has_current_point( CR))
            cairo_move_to( CR, x1, y1);
         else
         {
            cairo_get_current_point( CR, &x0, &y0);
            x2 = (float) x0;
            y2 = (float) y0;
         }

         c0x = x2 + (2.0 / 3.0) * (x1 - x2);
         c0y = y2 + (2.0 / 3.0) * (y1 - y2);
         c1x = x + (2.0 / 3.0) * (x1 - x);
         c1y = y + (2.0 / 3.0) * (y1 - y);
         cairo_curve_to( CR, c0x, c0y, c1x, c1y, x, y);
         break;
      }

      case CGPathCircleSegmentCommand :
         x1 = *f++;
         y1 = *f++;
         x  = *f++;
         y  = *f++;
         circle = CACircleMakeWithCenterAndPerimeter( CGPointMake( x1, y1),
                                                      CGPointMake( x, y));
         start_angle = CACircleAngleAtPoint( circle, current_point);
         end_angle   = CACircleAngleAtPoint( circle, CGPointMake( x, y));
         rotation_dir = CAAngleGetRotationDirection( start_angle, end_angle);

         if( rotation_dir == CARotationDirectionCounterClockWise)
            cairo_arc( CR, x1, y1, circle.radius, start_angle, end_angle);
         else
            cairo_arc_negative( CR, x1, y1, circle.radius, start_angle, end_angle);
         break;

      case CGPathCloseSubpathCommand :
         cairo_close_path( CR);
         x = start_point.x;
         y = start_point.y;
         break;

      case CGPathFillStyleCommand :
         x1 = *f++;
         cairo_set_fill_rule( CR,
                              x1 == CGPathFillStyleSolid
                              ? CAIRO_FILL_RULE_WINDING
                              : CAIRO_FILL_RULE_EVEN_ODD);
         continue;

      default :
         continue;
      }
      current_point = CGPointMake( x, y);
   }
}


//
// Gradient operations
//

static void   _setFillLinearGradient( void *ctx,
                                      CGPoint start,
                                      CGPoint end,
                                      CGColor startColor,
                                      CGColor endColor)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;

   _replace_pattern( &state->fill_pattern,
                     _linear_gradient( start,
                                       end,
                                       startColor,
                                       endColor,
                                       state->global_alpha));
}


static void   _setStrokeLinearGradient( void *ctx,
                                        CGPoint start,
                                        CGPoint end,
                                        CGColor startColor,
                                        CGColor endColor)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;

   _replace_pattern( &state->stroke_pattern,
                     _linear_gradient( start,
                                       end,
                                       startColor,
                                       endColor,
                                       state->global_alpha));
}


static void   _setFillBoxGradient( void *ctx,
                                   CGRect rect,
                                   CGFloat cornerRadius,
                                   CGColor color,
                                   CGFloat feather,
                                   CGColor featherColor)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;

   _replace_pattern( &state->fill_pattern,
                     _box_gradient( rect,
                                    cornerRadius,
                                    color,
                                    feather,
                                    featherColor,
                                    state->global_alpha));
}


static void   _setStrokeBoxGradient( void *ctx,
                                     CGRect rect,
                                     CGFloat cornerRadius,
                                     CGColor color,
                                     CGFloat feather,
                                     CGColor featherColor)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;

   _replace_pattern( &state->stroke_pattern,
                     _box_gradient( rect,
                                    cornerRadius,
                                    color,
                                    feather,
                                    featherColor,
                                    state->global_alpha));
}


static void   _setFillRadialGradient( void *ctx,
                                      CACircle circle,
                                      CGColor outerColor,
                                      CGFloat innerRadius,
                                      CGColor innerColor)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;

   _replace_pattern( &state->fill_pattern,
                     _radial_gradient( circle,
                                       outerColor,
                                       innerRadius,
                                       innerColor,
                                       state->global_alpha));
}


static void   _setStrokeRadialGradient( void *ctx,
                                        CACircle circle,
                                        CGColor outerColor,
                                        CGFloat innerRadius,
                                        CGColor innerColor)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;

   _replace_pattern( &state->stroke_pattern,
                     _radial_gradient( circle,
                                       outerColor,
                                       innerRadius,
                                        innerColor,
                                        state->global_alpha));
}


static void   _setFillImagePattern( void *ctx,
                                    CGTextureID textureID,
                                    CGRect rect,
                                    CARotation rotation,
                                    CGFloat alpha)
{
   struct mulle_cairo_state   *state;
   cairo_pattern_t            *pattern;
   CGFloat                    oldAlpha;

   state = _state( CR);
   if( ! state)
      return;

   oldAlpha = state->global_alpha;
   state->global_alpha = _clamp01( state->global_alpha * _clamp01( alpha));
   pattern = _image_pattern( state, textureID, rect, rotation);
   state->global_alpha = oldAlpha;
   if( ! pattern)
      return;
   cairo_pattern_set_filter( pattern, CAIRO_FILTER_BILINEAR);
   _replace_pattern( &state->fill_pattern, pattern);
}


static void   _setStrokeImagePattern( void *ctx,
                                      CGTextureID textureID,
                                      CGRect rect,
                                      CARotation rotation,
                                      CGFloat alpha)
{
   struct mulle_cairo_state   *state;
   cairo_pattern_t            *pattern;
   CGFloat                    oldAlpha;

   state = _state( CR);
   if( ! state)
      return;

   oldAlpha = state->global_alpha;
   state->global_alpha = _clamp01( state->global_alpha * _clamp01( alpha));
   pattern = _image_pattern( state, textureID, rect, rotation);
   state->global_alpha = oldAlpha;
   if( ! pattern)
      return;
   cairo_pattern_set_filter( pattern, CAIRO_FILTER_BILINEAR);
   _replace_pattern( &state->stroke_pattern, pattern);
}


//
// Font operations and basic text operations (Cairo toy text API fallback)
//

static CGFontID   _createFont( void *ctx, char *name, char *filename)
{
   struct mulle_cairo_state   *state;
   CGFontID                   font_id;
   struct mulle_cairo_font    *font;

   (void) ctx;
   state = _font_state();
   font_id = _register_font( state, name, filename);
#if defined( CAIRO_HAS_FT_FONT)
   font = _find_font_by_id( state, font_id);
   if( font && filename && *filename)
      _attach_font_face_from_file( state, font);
#endif
   return( font_id);
}


static CGFontID   _createFontMem( void *ctx,
                                  char *name,
                                  void *data,
                                  size_t length,
                                  BOOL freeData)
{
   struct mulle_cairo_state   *state;
   CGFontID                   font_id;
   struct mulle_cairo_font    *font;

   state = _font_state();
   font_id = _register_font( state, name, NULL);
#if defined( CAIRO_HAS_FT_FONT)
   font = _find_font_by_id( state, font_id);
   if( font && data && length)
      _attach_font_face_from_memory( state, font, data, length, freeData ? 1 : 0);
#else
   (void) data;
   (void) length;
   (void) freeData;
#endif
   return( font_id);
}


static CGFontID   _findFont( void *ctx, char *name)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *font;

   (void) ctx;
   state = _font_state();
   font = _find_font_by_name( state, name);
   return( font ? font->font_id : CGFontIDInvalid);
}


static CGFontID   _addFallbackFontId( void *ctx, CGFontID baseFont, CGFontID fallbackFont)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *base;
   struct mulle_cairo_font    *fallback;

   (void) ctx;
   state = _font_state();
   if( ! state)
      return( CGFontIDInvalid);
   if( baseFont == CGFontIDInvalid || fallbackFont == CGFontIDInvalid)
      return( CGFontIDInvalid);
   if( baseFont == fallbackFont)
      return( baseFont);

   base = _find_font_by_id( state, baseFont);
   fallback = _find_font_by_id( state, fallbackFont);
   if( ! base || ! fallback)
      return( CGFontIDInvalid);
   if( ! _append_font_fallback( base, fallbackFont))
      return( CGFontIDInvalid);
   return( baseFont);
}


static CGFontID   _addFallbackFont( void *ctx, char *baseFont, char *fallbackFont)
{
   CGFontID   baseID;
   CGFontID   fallbackID;

   baseID = _findFont( ctx, baseFont);
   fallbackID = _findFont( ctx, fallbackFont);
   return( _addFallbackFontId( ctx, baseID, fallbackID));
}


static void   _resetFallbackFontsId( void *ctx, NSInteger baseFont)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *base;

   (void) ctx;
   state = _font_state();
   if( ! state)
      return;

   if( baseFont == CGFontIDInvalid)
   {
      for( base = state->fonts; base; base = base->next)
         _clear_font_fallbacks( base);
      return;
   }
   base = _find_font_by_id( state, baseFont);
   if( base)
      _clear_font_fallbacks( base);
}


static void   _resetFallbackFonts( void *ctx, char *baseFont)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *base;

   (void) ctx;
   state = _font_state();
   if( ! state)
      return;

   if( ! baseFont)
   {
      _resetFallbackFontsId( ctx, CGFontIDInvalid);
      return;
   }
   base = _find_font_by_name( state, baseFont);
   if( base)
      _clear_font_fallbacks( base);
}

static CGFloat   _fontSize( void *ctx, CGFloat size)
{
   struct mulle_cairo_state   *state;
   CGFloat                    computed;

   state = _state( CR);
   if( ! state)
      return( size);

   if( size < 1.0)
      computed = 1.0;
   else if( size > 2044.0)
      computed = 2044.0;
   else
      computed = floor( size * 10.0) / 10.0;

   state->font_size = computed;
   cairo_set_font_size( CR, computed);
   return( computed);
}


static void   _fontBlur( void *ctx, CGFloat blur)
{
   (void) ctx;
   (void) blur;
}


static void   _textLetterSpacing( void *ctx, CGFloat spacing)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;
   state->text_letter_spacing = spacing;
}


static void   _textLineHeight( void *ctx, CGFloat lineHeight)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;
   state->text_line_height = lineHeight;
}


static void   _textAlign( void *ctx, CGCombinedTextAlign align)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;
   state->text_align = align;
}


static void   _fontFaceId( void *ctx, CGFontID fontID)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *font;

   state = _state( CR);
   if( ! state)
      return;

   font = _find_font_by_id( _font_state(), fontID);
   if( ! font)
      return;

   state->current_font_id = fontID;
   if( font->name && *font->name)
      cairo_select_font_face( CR,
                              font->name,
                              CAIRO_FONT_SLANT_NORMAL,
                              CAIRO_FONT_WEIGHT_NORMAL);
#if defined( CAIRO_HAS_FT_FONT)
   if( font->cairo_font_face)
      cairo_set_font_face( CR, font->cairo_font_face);
#endif
}


static void   _fontFace( void *ctx, char *fontname)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *font;

   if( ! fontname || ! *fontname)
      return;

   state = _state( CR);
   if( state)
   {
      font = _find_font_by_name( _font_state(), fontname);
      if( font)
      {
         state->current_font_id = font->font_id;
 #if defined( CAIRO_HAS_FT_FONT)
         if( font->cairo_font_face)
         {
            cairo_set_font_face( CR, font->cairo_font_face);
            return;
         }
 #endif
      }
   }
   cairo_select_font_face( CR, fontname, CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_NORMAL);
}


static void   _textColor( void *ctx, CGColor color)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;
   state->text_color = color;
}


static void   _textBackgroundColor( void *ctx, CGColor color)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;
   state->text_background_color = color;
}


static void   _clearType( void *ctx, BOOL enable)
{
   struct mulle_cairo_state   *state;

   state = _state( CR);
   if( ! state)
      return;
   state->text_antialias = enable
                           ? CAIRO_ANTIALIAS_SUBPIXEL
                           : CAIRO_ANTIALIAS_GRAY;
   _apply_text_antialias( ctx);
}


static CGFloat   _text( void *ctx, CGPoint point, char *s, size_t length)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *base;
   struct mulle_cairo_font    *font;
   cairo_text_extents_t       extents;
   cairo_text_extents_t       total;
   cairo_font_extents_t       font_extents;
   CGPoint                    anchor;
   char                       *tmp;
   char                       *p;
   char                       *end;
   size_t                     run_length;
   size_t                     n;
   double                     x;

   if( ! s)
      return( 0.0);

   state = _state( CR);
   base  = state ? _find_font_by_id( _font_state(), state->current_font_id) : NULL;
   if( state)
   {
      cairo_set_font_size( CR, state->font_size);
      cairo_set_source_rgba( CR,
                             state->text_color.r,
                             state->text_color.g,
                             state->text_color.b,
                             _clamp01( state->text_color.a * state->global_alpha));
   }

   n = (length == (size_t) -1) ? strlen( s) : length;
   _text_runs_extents( ctx, base, s, n, &total);

   //
   // the anchor needs the advance of the whole string, the ascent of the base
   // face, so measure first and draw afterwards
   //
   _select_font( ctx, base);
   cairo_font_extents( CR, &font_extents);
   anchor = _compute_text_anchor( state, point, &total, &font_extents);

   tmp = malloc( n + 1);
   if( ! tmp)
      return( total.x_advance);

   p   = s;
   end = &s[ n];
   x   = anchor.x;
   while( p < end)
   {
      font = _next_text_run( base, &p, end, &run_length);
      if( ! run_length)
         break;
      memcpy( tmp, p - run_length, run_length);
      tmp[ run_length] = 0;

      _select_font( ctx, font);
      cairo_text_extents( CR, tmp, &extents);
      cairo_move_to( CR, x, anchor.y);
      cairo_show_text( CR, tmp);
      x += extents.x_advance;
   }

   free( tmp);
   _select_font( ctx, base);
   return( total.x_advance);
}


static void   _textBox( void *ctx, CGPoint point, CGFloat breakRowWidth, char *s, size_t length)
{
   struct UITextRow   rows[ 256];
   NSUInteger         n_rows;
   NSUInteger         i;
   struct mulle_cairo_state   *state;
   CGFloat            line_step;

   if( ! s)
      return;

   n_rows = _textBreakLines( ctx,
                             s,
                             length,
                             breakRowWidth,
                             rows,
                             256,
                             sizeof( struct UITextRow));
   state = _state( CR);
   line_step = state ? (state->font_size * state->text_line_height) : 0.0;
   if( line_step <= 0.0)
      line_step = state ? state->font_size : 14.0;

   for( i = 0; i < n_rows; ++i)
   {
      struct UITextRow   *row;

      row = &rows[ i];
      if( ! row->range.length)
         continue;
      _text( ctx,
             CGPointMake( point.x, point.y + i * line_step),
             &s[ row->range.location],
             row->range.length);
   }
}


static CGTextBoundsInfo   _textBounds( void *ctx, CGPoint point, char *s, size_t length)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *base;
   cairo_text_extents_t       extents;
   cairo_font_extents_t       font_extents;
   CGTextBoundsInfo           info;
   CGRect                     bbox;
   CGPoint                    anchor;
   size_t                     n;

   if( ! s)
      return( CGTextBoundsInfoNull);

   state = _state( CR);
   base  = state ? _find_font_by_id( _font_state(), state->current_font_id) : NULL;
   if( state)
      cairo_set_font_size( CR, state->font_size);

   n = (length == (size_t) -1) ? strlen( s) : length;
   _text_runs_extents( ctx, base, s, n, &extents);

   _select_font( ctx, base);
   cairo_font_extents( CR, &font_extents);
   anchor = _compute_text_anchor( state, point, &extents, &font_extents);
   bbox   = CGRectMake( anchor.x + extents.x_bearing,
                        anchor.y + extents.y_bearing,
                        extents.width,
                        extents.height);

   info = CGTextBoundsInfoMake( bbox, extents.x_advance);
   return( info);
}


static CGRect   _textVisualBounds( void *ctx, CGPoint point, char *s, size_t length)
{
   CGTextBoundsInfo   info;

   info = _textBounds( ctx, point, s, length);
   return( info.bounds);
}


static void   _textBoxBounds( void *ctx,
                              CGPoint point,
                              char *s,
                              size_t length,
                              CGFloat breakRowWidth,
                              CGRect *bbox)
{
   struct UITextRow           rows[ 256];
   NSUInteger                 n_rows;
   NSUInteger                 i;
   struct mulle_cairo_state   *state;
   CGFloat                    line_step;
   CGRect                     union_box;

   if( ! bbox)
      return;
   *bbox = CGRectNull;
   if( ! s)
      return;

   n_rows = _textBreakLines( ctx,
                             s,
                             length,
                             breakRowWidth,
                             rows,
                             256,
                             sizeof( struct UITextRow));
   if( ! n_rows)
      return;

   state = _state( CR);
   line_step = state ? (state->font_size * state->text_line_height) : 0.0;
   if( line_step <= 0.0)
      line_step = state ? state->font_size : 14.0;

   union_box = CGRectNull;
   for( i = 0; i < n_rows; ++i)
   {
      struct UITextRow     *row;
      CGTextBoundsInfo     info;
      CGRect               row_box;

      row = &rows[ i];
      if( ! row->range.length)
         continue;
      info = _textBounds( ctx,
                          CGPointMake( point.x, point.y + i * line_step),
                          &s[ row->range.location],
                          row->range.length);
      row_box = info.bounds;
      if( CGRectIsNull( union_box))
         union_box = row_box;
      else
         union_box = CGRectUnion( union_box, row_box);
   }
   *bbox = union_box;
}


static NSUInteger   _textGlyphPositions( void *ctx,
                                         CGPoint point,
                                         char *s,
                                         size_t length,
                                         struct UIGlyphPosition *positions,
                                         NSInteger maxPositions)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *base;
   struct mulle_cairo_font    *font;
   size_t                     n;
   char                       *end;
   char                       *p;
   NSInteger                  count;
   cairo_font_extents_t       font_extents;
   cairo_scaled_font_t        *scaled_font;
   cairo_text_extents_t       text_extents;
   CGPoint                    cursor;

   if( ! s || maxPositions <= 0 || ! positions)
      return( 0);

   state = _state( CR);
   base  = state ? _find_font_by_id( _font_state(), state->current_font_id) : NULL;
   n     = (length == (size_t) -1) ? strlen( s) : length;

   _select_font( ctx, base);
   cairo_font_extents( CR, &font_extents);
   _text_runs_extents( ctx, base, s, n, &text_extents);
   _select_font( ctx, base);

   end    = &s[ n];
   p      = s;
   count  = 0;
   cursor = _compute_text_anchor( state, point, &text_extents, &font_extents);

   while( p < end && count < maxPositions)
   {
      size_t                char_len;
      char                  *tmp;
      cairo_glyph_t         *glyphs;
      int                   num_glyphs;
      cairo_text_cluster_t  *clusters;
      int                   num_clusters;
      cairo_text_cluster_flags_t cluster_flags;
      cairo_text_extents_t  ext;
      cairo_status_t        status;
      double                xmin;
      double                xmax;
      double                ymin;
      double                ymax;

      char_len = _utf8_char_length( (unsigned char) *p);
      if( char_len > (size_t) (end - p))
         char_len = (size_t) (end - p);

      //
      // each character is measured with the face that will draw it, so a
      // position is where that glyph really lands
      //
      font = _font_for_char( base, p, char_len);
      _select_font( ctx, font);
      scaled_font = cairo_get_scaled_font( CR);
      if( ! scaled_font)
         break;

      tmp = malloc( char_len + 1);
      if( ! tmp)
         break;
      memcpy( tmp, p, char_len);
      tmp[ char_len] = 0;

      glyphs = NULL;
      num_glyphs = 0;
      clusters = NULL;
      num_clusters = 0;
      cluster_flags = 0;
      memset( &ext, 0, sizeof( ext));

      status = cairo_scaled_font_text_to_glyphs( scaled_font,
                                                 cursor.x,
                                                 cursor.y,
                                                 tmp,
                                                 -1,
                                                 &glyphs,
                                                 &num_glyphs,
                                                 &clusters,
                                                 &num_clusters,
                                                 &cluster_flags);
      if( status == CAIRO_STATUS_SUCCESS && num_glyphs > 0)
         cairo_scaled_font_glyph_extents( scaled_font, glyphs, num_glyphs, &ext);
      else
         cairo_text_extents( CR, tmp, &ext);

      free( tmp);

      xmin = cursor.x + ext.x_bearing;
      xmax = xmin + ext.width;

      if( cursor.x < xmin)
         xmin = cursor.x;
      if( cursor.x + ext.x_advance > xmax)
         xmax = cursor.x + ext.x_advance;

      ymin = cursor.y + ext.y_bearing;
      ymax = ymin + ext.height;
      if( xmax < xmin)
      {
         double   swap;

         swap = xmin;
         xmin = xmax;
         xmax = swap;
      }
      if( ymax < ymin)
      {
         double   swap;

         swap = ymin;
         ymin = ymax;
         ymax = swap;
      }
      xmin = floor( xmin - 1.0);
      xmax = floor( xmax + 1.0);
      ymin -= 1.0;
      ymax += 1.0;

      positions[ count].str  = p;
      positions[ count].x    = cursor.x;
      positions[ count].minx = xmin;
      positions[ count].maxx = xmax;
      positions[ count].miny = ymin;
      positions[ count].maxy = ymax;

      cursor.x += ext.x_advance;
      if( state)
         cursor.x += state->text_letter_spacing;

      if( glyphs)
         cairo_glyph_free( glyphs);
      if( clusters)
         cairo_text_cluster_free( clusters);
      ++count;
      p += char_len;
   }
   return( count);
}


static NSUInteger   _textBreakLines( void *ctx,
                                     char *s,
                                     size_t length,
                                     CGFloat breakRowWidth,
                                     struct UITextRow *rows,
                                     NSUInteger maxRows,
                                     size_t textRowSize)
{
   struct mulle_cairo_state   *state;
   struct mulle_cairo_font    *base;
   size_t                     n;
   char                       *text_end;
   char                       *line_start;
   char                       *line_end;
   char                       *token_start;
   char                       *token_end;
   char                       *break_point;
   NSUInteger                 line_count;
   NSInteger                  i;
   int                        did_overflow;
   CGFloat                    x;
   CGFloat                    token_width;
   CGFloat                    line_width;

   if( ! s || ! maxRows || textRowSize < sizeof( struct UITextRow))
      return( 0);

   state = _state( CR);
   if( state)
      cairo_set_font_size( CR, state->font_size);

   if( breakRowWidth <= 0.0)
      breakRowWidth = FLT_MAX;

   n = (length == (size_t) -1) ? strlen( s) : length;
   base     = state ? _find_font_by_id( _font_state(), state->current_font_id) : NULL;
   text_end = &s[ n];
   line_start = s;
   line_count = 0;

   while( line_start < text_end && line_count < maxRows)
   {
      struct UITextRow    *row;
      size_t              break_len;

      while( line_start < text_end)
      {
         break_len = _utf8_line_break_length( line_start, (size_t) (text_end - line_start));
         if( ! break_len)
            break;
         line_start += break_len;
      }
      if( line_start >= text_end)
         break;

      line_end = line_start;
      break_point = line_start;
      did_overflow = 0;
      x = 0.0;

      while( line_end < text_end &&
             ! _utf8_line_break_length( line_end, (size_t) (text_end - line_end)))
      {
         cairo_text_extents_t   ext;
         size_t                 char_len;
         size_t                 wrap_break_len;

         token_start = line_end;
         char_len = _utf8_char_length( (unsigned char) *line_end);
         if( char_len > (size_t) (text_end - line_end))
            char_len = (size_t) (text_end - line_end);
         token_end = line_end + char_len;

         _text_runs_extents( ctx, base, token_start, char_len, &ext);

         token_width = ext.x_advance;
         if( state)
            token_width += state->text_letter_spacing;

         wrap_break_len = _utf8_wrap_break_length( token_start, (size_t) (text_end - token_start));
         if( wrap_break_len && token_end > token_start)
            break_point = token_end;

         if( x + token_width > breakRowWidth && line_end > line_start)
         {
            did_overflow = 1;
            break;
         }

         x += token_width;
         line_end = token_end;
      }

      if( did_overflow && break_point > line_start && break_point < line_end)
      {
         line_end = break_point;
      }

      while( line_end > line_start)
      {
         size_t   space_len;

         if( _is_ascii_space( line_end - 1, 1))
         {
            --line_end;
            continue;
         }

         if( (size_t) (line_end - line_start) >= 3)
         {
            space_len = _utf8_horizontal_space_length( line_end - 3, 3);
            if( space_len == 3)
            {
               line_end -= 3;
               continue;
            }
         }
         break;
      }

      if( rows)
      {
         row = (struct UITextRow *) ((char *) rows + (line_count * textRowSize));
         row->range.location = line_start - s;
         row->range.length = line_end - line_start;

         if( row->range.length)
         {
            cairo_text_extents_t ext;

            _text_runs_extents( ctx, base, line_start, row->range.length, &ext);

            line_width = ext.x_advance;
            row->width = line_width;
            row->minx = ext.x_bearing;
            row->maxx = ext.x_bearing + ext.width;
         }
         else
         {
            row->width = 0.0;
            row->minx = 0.0;
            row->maxx = 0.0;
         }
      }

      ++line_count;

      i = (NSInteger) (line_end - s);
      while( i < (NSInteger) n)
      {
         size_t   space_len;

         space_len = _utf8_horizontal_space_length( &s[ i], (size_t) ((NSInteger) n - i));
         if( ! space_len)
            break;
         i += (NSInteger) space_len;
      }
      if( i < (NSInteger) n)
      {
         size_t   line_break_len;

         line_break_len = _utf8_line_break_length( &s[ i], (size_t) ((NSInteger) n - i));
         if( line_break_len)
            i += (NSInteger) line_break_len;
      }
      line_start = &s[ i];
   }
   return( line_count);
}


static CGTextMetrics   _textMetrics( void *ctx)
{
   struct mulle_cairo_state   *state;
   cairo_font_extents_t       extents;
   CGFloat                    ascender;
   CGFloat                    descender;
   CGFloat                    total;
   CGFloat                    lineHeight;
   CGFloat                    scale;

   state = _state( CR);

#if defined( CAIRO_HAS_FT_FONT)
   {
      struct mulle_cairo_font   *font;
      FT_Face                   face;
      int                       ascent;
      int                       descent;
      int                       lineGap;
      int                       height;

      font = state ? _find_font_by_id( _font_state(), state->current_font_id) : NULL;
      face = font ? font->ft_face : NULL;
      if( face && face->units_per_EM)
      {
         ascent  = face->ascender;
         descent = face->descender;
         lineGap = face->height - (ascent - descent);
         ascent += lineGap;
         height  = ascent - descent;
         if( height > 0)
         {
            lineHeight = state && state->font_size > 0.0 ? state->font_size : height;
            ascender   = lineHeight * (CGFloat) ascent / (CGFloat) height;
            descender  = lineHeight * (CGFloat) -descent / (CGFloat) height;
            return( CGTextMetricsMake( ascender, descender, lineHeight));
         }
      }
   }
#endif

   cairo_font_extents( CR, &extents);

   ascender  = fabs( extents.ascent);
   descender = fabs( extents.descent);
   total     = ascender + descender;

   lineHeight = state && state->font_size > 0.0 ? state->font_size : total;
   scale      = total > 0.0 ? lineHeight / total : 1.0;

   return( CGTextMetricsMake( ascender * scale,
                              descender * scale,
                              lineHeight));
}


static void   *_getFontHandle( void *ctx, int font)
{
   struct mulle_cairo_font    *entry;

   (void) ctx;
   entry = _find_font_by_id( _font_state(), font);
#if defined( CAIRO_HAS_FT_FONT)
   if( entry && entry->ft_face)
      return( entry->ft_face);
#endif
   return( entry);
}


static void   _traceComment( void *ctx, char *comment)
{
   (void) ctx;
   (void) comment;
}


static void   _trace( void *ctx, FILE *fp)
{
   cairo_status_t   status;
   char             *s;

   if( ! fp)
      return;
   status = cairo_status( CR);
   s = (char *) cairo_status_to_string( status);
   fprintf( fp, "Cairo status: %s\n", s ? s : "unknown");
}


static struct mulle_cairo_framebuffer   *
   _find_framebuffer( struct mulle_cairo_state *state, void *fb)
{
   struct mulle_cairo_framebuffer   *p;

   for( p = state ? state->framebuffers : NULL; p; p = p->next)
      if( p == fb)
         return( p);
   return( NULL);
}


static void *   _createFramebuffer( void *ctx, int w, int h, int imageFlags)
{
   struct mulle_cairo_state        *state;
   struct mulle_cairo_framebuffer  *fb;
   cairo_status_t                  status;

   state = _state( ROOTCR);
   if( ! state || w <= 0 || h <= 0)
      return( NULL);

   fb = calloc( 1, sizeof( struct mulle_cairo_framebuffer));
   if( ! fb)
      return( NULL);

   fb->surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, w, h);
   status = cairo_surface_status( fb->surface);
   if( status != CAIRO_STATUS_SUCCESS)
   {
      cairo_surface_destroy( fb->surface);
      free( fb);
      return( NULL);
   }

   fb->cr = cairo_create( fb->surface);
   status = cairo_status( fb->cr);
   if( status != CAIRO_STATUS_SUCCESS)
   {
      cairo_destroy( fb->cr);
      cairo_surface_destroy( fb->surface);
      free( fb);
      return( NULL);
   }

   fb->width = w;
   fb->height = h;
   fb->image_flags = imageFlags;
   fb->image_id = CGTextureIDInvalid;
   fb->next = state->framebuffers;
   state->framebuffers = fb;
   return( fb);
}


static void   _deleteFramebuffer( void *ctx, void *fb)
{
   struct mulle_cairo_state        *state;
   struct mulle_cairo_framebuffer  *p;
   struct mulle_cairo_framebuffer  *prev;

   state = _state( ROOTCR);
   if( ! state || ! fb)
      return;

   prev = NULL;
   for( p = state->framebuffers; p; p = p->next)
   {
      if( p == fb)
         break;
      prev = p;
   }
   if( ! p)
      return;

   if( state->bound_framebuffer == p)
      state->bound_framebuffer = NULL;
   if( prev)
      prev->next = p->next;
   else
      state->framebuffers = p->next;

   if( p->image_id != CGTextureIDInvalid)
      _delete_image( state, p->image_id);

   if( p->cr)
      cairo_destroy( p->cr);
   if( p->surface)
      cairo_surface_destroy( p->surface);
   free( p);
}


static void   _bindFramebuffer( void *ctx, void *fb)
{
   struct mulle_cairo_state        *state;
   struct mulle_cairo_framebuffer  *entry;

   state = _state( ROOTCR);
   if( ! state)
      return;
   if( ! fb)
   {
      state->bound_framebuffer = NULL;
      return;
   }
   entry = _find_framebuffer( state, fb);
   if( entry)
      state->bound_framebuffer = entry;
}


static void   _bindDrawFramebuffer( void *ctx, void *fb)
{
   _bindFramebuffer( ctx, fb);
}


static int   _framebufferTextureID( void *ctx, void *fb)
{
   struct mulle_cairo_state        *state;
   struct mulle_cairo_framebuffer  *entry;

   (void) ctx;

   if( ! fb)
      return( CGTextureIDInvalid);

   state = _state( ROOTCR);
   entry = _find_framebuffer( state, fb);
   if( ! entry || ! entry->surface)
      return( CGTextureIDInvalid);

   if( entry->image_id == CGTextureIDInvalid)
   {
      cairo_surface_reference( entry->surface);
      entry->image_id = _register_image( state, entry->surface, entry->image_flags);
      if( entry->image_id == CGTextureIDInvalid)
         cairo_surface_destroy( entry->surface);
   }
   return( (int) entry->image_id);
}

//
// The global function table instance
// This will be populated with all function pointers
//

MULLE_CG_CAIRO_GLOBAL_VAR
CGFunctionTable   CGCairoFunctionTable =
{
   .beginFrame   = _beginFrame,
   .cancelFrame  = _cancelFrame,
   .endFrame     = _endFrame,

   .save         = _save,
   .restore      = _restore,
   .reset        = _reset,

   .globalCompositeOperation = _globalCompositeOperation,
   .globalCompositeBlendFunc = _globalCompositeBlendFunc,
   .globalCompositeBlendFuncSeparate = _globalCompositeBlendFuncSeparate,

   .resetTransform    = _resetTransform,
   .transform         = _transform,
   .currentTransform  = _currentTransform,
   .translate         = _translate,
   .rotate            = _rotate,
   .scale             = _scale,
   .skewX             = _skewX,
   .skewY             = _skewY,

   .createImage       = _createImage,
   .createImageMem    = _createImageMem,
   .createImageRGBA   = _createImageRGBA,
   .updateImage       = _updateImage,
   .imageSize         = _imageSize,
   .deleteImage       = _deleteImage,

   .beginPath         = _beginPath,
   .moveTo            = _moveTo,
   .lineTo            = _lineTo,
   .bezierTo          = _bezierTo,
   .quadTo            = _quadTo,
   .arcTo             = _arcTo,
   .closePath         = _closePath,
   .pathWinding       = _pathWinding,
   .rect              = _rect,
   .roundedRect       = _roundedRect,
   .roundedRectVarying= _roundedRectVarying,
   .ellipse           = _ellipse,
   .arc               = _arc,
   .arcRadians        = _arcRadians,
   .fill              = _fill,
   .stroke            = _stroke,
   .addCGPath         = _addCGPath,

   .scissor           = _scissor,
   .intersectScissor  = _intersectScissor,
   .resetScissor      = _resetScissor,
   .clip              = _clip,
   .resetClip         = _resetClip,

   .fillColor         = _fillColor,
   .strokeColor       = _strokeColor,
   .bezierTessellation = _bezierTessellation,
   .miterLimit        = _miterLimit,
   .strokeWidth       = _strokeWidth,
   .lineCap           = _lineCap,
   .lineJoin          = _lineJoin,
   .globalAlpha       = _globalAlpha,
   .shapeAntiAlias    = _shapeAntiAlias,

   .setFillLinearGradient   = _setFillLinearGradient,
   .setStrokeLinearGradient = _setStrokeLinearGradient,
   .setFillBoxGradient      = _setFillBoxGradient,
   .setStrokeBoxGradient    = _setStrokeBoxGradient,
   .setFillRadialGradient   = _setFillRadialGradient,
   .setStrokeRadialGradient = _setStrokeRadialGradient,
   .setFillImagePattern     = _setFillImagePattern,
   .setStrokeImagePattern   = _setStrokeImagePattern,

   .trace                   = _trace,
   .traceComment            = _traceComment
};


MULLE_CG_CAIRO_GLOBAL_VAR
CGFontFunctionTable   CGCairoFontFunctionTable =
{
   .save                    = _save,
   .restore                 = _restore,
   .reset                   = _reset,

   .createFont              = _createFont,
   .createFontMem           = _createFontMem,
   .findFont                = _findFont,
   .addFallbackFontId       = _addFallbackFontId,
   .addFallbackFont         = _addFallbackFont,
   .resetFallbackFontsId    = _resetFallbackFontsId,
   .resetFallbackFonts      = _resetFallbackFonts,

   .fontSize                = _fontSize,
   .fontBlur                = _fontBlur,
   .textLetterSpacing       = _textLetterSpacing,
   .textLineHeight          = _textLineHeight,
   .textAlign               = _textAlign,
   .fontFaceId              = _fontFaceId,
   .fontFace                = _fontFace,
   .textColor               = _textColor,
   .textBackgroundColor     = _textBackgroundColor,
   .clearType               = _clearType,

   .text                    = _text,
   .textBox                 = _textBox,
   .textBounds              = _textBounds,
   .textVisualBounds        = _textVisualBounds,
   .textBoxBounds           = _textBoxBounds,
   .textGlyphPositions      = _textGlyphPositions,
   .textBreakLines          = _textBreakLines,
   .textMetrics             = _textMetrics,
   .getFontHandle           = _getFontHandle,
   // .attributedText is not implemented by the Cairo backend yet
};


MULLE_CG_CAIRO_GLOBAL_VAR
CGBackendFunctionTable   CGCairoBackendFunctionTable =
{
   .createFramebuffer    = _createFramebuffer,
   .deleteFramebuffer    = _deleteFramebuffer,
   .bindFramebuffer      = _bindFramebuffer,
   .bindDrawFramebuffer  = _bindDrawFramebuffer,
   .framebufferTextureID = _framebufferTextureID,
};
