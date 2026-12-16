#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGTypes.h>
#include <cairo/cairo.h>
#include <fontconfig/fontconfig.h>
#include <stdio.h>

extern CGFunctionTable   CGCairoFunctionTable;

int main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   CGFontID          sans_id;
   CGFontID          serif_id;
   CGFontID          rc;
   char              utf8_text[] = "A\xe2\x82\xac";
   CGFloat           width_no_fallback;
   CGFloat           width_with_fallback;
   CGFloat           width_after_reset;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 260, 120);
   cr = cairo_create( surface);

   sans_id = CGCairoFontFunctionTable.createFont( cr, "Sans", "unused");
   serif_id = CGCairoFontFunctionTable.createFont( cr, "Serif", "unused");
   if( sans_id == CGFontIDInvalid || serif_id == CGFontIDInvalid)
   {
      printf( "fallbackRegistry: FAILED\n");
      return( 1);
   }

   CGCairoFontFunctionTable.fontSize( cr, 18.0);
   CGCairoFontFunctionTable.fontFaceId( cr, sans_id);
   width_no_fallback = CGCairoFontFunctionTable.text( cr,
                                                  CGPointMake( 10.0, 24.0),
                                                  utf8_text,
                                                  (size_t) -1);

   rc = CGCairoFontFunctionTable.addFallbackFontId( cr, sans_id, serif_id);
   if( rc != sans_id)
   {
      printf( "addFallbackFontId: FAILED\n");
      return( 1);
   }
   width_with_fallback = CGCairoFontFunctionTable.text( cr,
                                                    CGPointMake( 10.0, 48.0),
                                                    utf8_text,
                                                    (size_t) -1);

   CGCairoFontFunctionTable.resetFallbackFontsId( cr, sans_id);
   width_after_reset = CGCairoFontFunctionTable.text( cr,
                                                  CGPointMake( 10.0, 72.0),
                                                  utf8_text,
                                                  (size_t) -1);

   if( width_no_fallback <= 0.0 || width_with_fallback <= 0.0 || width_after_reset <= 0.0)
   {
      printf( "fallbackMetrics: FAILED\n");
      return( 1);
   }
   printf( "fallbackById: OK\n");
   printf( "w0=%.2f w1=%.2f w2=%.2f\n",
           width_no_fallback,
           width_with_fallback,
           width_after_reset);

   rc = CGCairoFontFunctionTable.addFallbackFont( cr, "Sans", "Serif");
   if( rc != sans_id)
   {
      printf( "addFallbackFont: FAILED\n");
      return( 1);
   }
   CGCairoFontFunctionTable.resetFallbackFonts( cr, "Sans");
   printf( "fallbackByName: OK\n");

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   /* cairo's toy font API and fontconfig behind it keep process-wide caches.
      Release them so a leak check only reports memory owned by this test. */
   cairo_debug_reset_static_data();
   FcFini();
   printf( "Fallback operations work!\n");
   return( 0);
}
