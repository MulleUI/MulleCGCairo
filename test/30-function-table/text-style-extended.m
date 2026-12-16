#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGTypes.h>
#include <cairo/cairo.h>
#include <fontconfig/fontconfig.h>
#include <stdio.h>
#include <string.h>

extern CGFunctionTable   CGCairoFunctionTable;

int main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   CGFontID          sans_id;
   CGFontID          serif_id;
   CGTextBoundsInfo  info;
   CGRect            visual;
   FILE              *fp;
   char              trace_buf[ 128];
   size_t            trace_n;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 220, 120);
   cr = cairo_create( surface);

   if( ! CGCairoFontFunctionTable.createFont ||
       ! CGCairoFontFunctionTable.fontFace ||
       ! CGCairoFontFunctionTable.fontBlur ||
       ! CGCairoFontFunctionTable.textLetterSpacing ||
       ! CGCairoFontFunctionTable.textAlign ||
       ! CGCairoFontFunctionTable.textBackgroundColor ||
       ! CGCairoFontFunctionTable.textVisualBounds ||
       ! CGCairoFunctionTable.trace)
   {
      printf( "textStyleExtended: NOT IMPLEMENTED\n");
      return( 1);
   }

   sans_id = CGCairoFontFunctionTable.createFont( cr, "Sans", "unused");
   serif_id = CGCairoFontFunctionTable.createFont( cr, "Serif", "unused");
   if( sans_id == CGFontIDInvalid || serif_id == CGFontIDInvalid)
   {
      printf( "fontSetup: FAILED\n");
      return( 1);
   }

   CGCairoFontFunctionTable.fontSize( cr, 16.0);
   CGCairoFontFunctionTable.fontFace( cr, "Serif");
   CGCairoFontFunctionTable.fontBlur( cr, 1.0);
   CGCairoFontFunctionTable.textLetterSpacing( cr, 1.5);
   CGCairoFontFunctionTable.textAlign( cr, CGTextAlignCenter | CGTextAlignTop);
   CGCairoFontFunctionTable.textBackgroundColor( cr, CGColorMake( 0.2, 0.2, 0.2, 0.8));
   CGCairoFontFunctionTable.textColor( cr, CGColorMake( 1.0, 1.0, 1.0, 1.0));

   info = CGCairoFontFunctionTable.textBounds( cr,
                                           CGPointMake( 110.0, 30.0),
                                           "Style",
                                           (size_t) -1);
   visual = CGCairoFontFunctionTable.textVisualBounds( cr,
                                                   CGPointMake( 110.0, 30.0),
                                                   "Style",
                                                   (size_t) -1);
   if( info.size <= 0.0 || CGRectIsNull( visual) || visual.size.width <= 0.0)
   {
      printf( "textBoundsVisual: FAILED\n");
      return( 1);
   }
   printf( "textBoundsVisual: OK\n");

   CGCairoFontFunctionTable.text( cr, CGPointMake( 110.0, 60.0), "Style", (size_t) -1);
   printf( "textStyleSetters: OK\n");

   fp = tmpfile();
   if( ! fp)
   {
      printf( "trace: FAILED\n");
      return( 1);
   }
   memset( trace_buf, 0, sizeof( trace_buf));
   CGCairoFunctionTable.trace( cr, fp);
   rewind( fp);
   trace_n = fread( trace_buf, 1, sizeof( trace_buf) - 1, fp);
   fclose( fp);
   if( trace_n == 0)
   {
      printf( "trace: FAILED\n");
      return( 1);
   }
   printf( "trace: OK\n");

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   /* cairo's toy font API and fontconfig behind it keep process-wide caches.
      Release them so a leak check only reports memory owned by this test. */
   cairo_debug_reset_static_data();
   FcFini();
   printf( "Extended text style operations work!\n");
   return( 0);
}
