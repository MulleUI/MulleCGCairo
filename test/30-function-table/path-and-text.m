#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGTypes.h>
#include <mulle-path/CGPath.h>
#include <cairo/cairo.h>
#include <fontconfig/fontconfig.h>
#include <stdio.h>

extern CGFunctionTable   CGCairoFunctionTable;

static int   _surface_has_content( cairo_surface_t *surface)
{
   unsigned char   *data;
   int             stride;
   int             x;
   int             y;

   cairo_surface_flush( surface);
   data = cairo_image_surface_get_data( surface);
   stride = cairo_image_surface_get_stride( surface);
   for( y = 0; y < cairo_image_surface_get_height( surface); ++y)
   {
      unsigned char   *row;

      row = &data[ y * stride];
      for( x = 0; x < cairo_image_surface_get_width( surface); ++x)
      {
         unsigned char   *px;

         px = &row[ x * 4];
         if( px[ 0] || px[ 1] || px[ 2] || px[ 3])
            return( 1);
      }
   }
   return( 0);
}

int main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   CGMutablePathRef  path;
   CGFloat           adv;
   CGTextBoundsInfo  bounds;
   CGTextMetrics     metrics;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 160, 120);
   cr = cairo_create( surface);

   if( ! CGCairoFunctionTable.addCGPath ||
       ! CGCairoFunctionTable.beginPath ||
       ! CGCairoFunctionTable.fillColor ||
       ! CGCairoFunctionTable.fill)
   {
      printf( "addCGPath: NOT IMPLEMENTED\n");
      return( 1);
   }

   path = CGPathCreateMutable();
   CGPathMoveToPoint( path, CGPointMake( 10.0, 10.0));
   CGPathAddLineToPoint( path, CGPointMake( 100.0, 10.0));
   CGPathAddQuadToPoint( path, CGPointMake( 120.0, 60.0), CGPointMake( 80.0, 90.0));
   CGPathAddCurveToPoint( path,
                          CGPointMake( 60.0, 100.0),
                          CGPointMake( 20.0, 90.0),
                          CGPointMake( 10.0, 10.0));
   CGPathCloseSubpath( path);

   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.addCGPath( cr, path);
   CGCairoFunctionTable.fillColor( cr, CGColorMake( 0.2, 0.8, 0.2, 1.0));
   CGCairoFunctionTable.fill( cr);
   CGPathDestroy( path);

   if( ! _surface_has_content( surface))
   {
      printf( "addCGPath: FAILED\n");
      return( 1);
   }
   printf( "addCGPath: OK\n");

   if( ! CGCairoFontFunctionTable.fontSize ||
       ! CGCairoFontFunctionTable.textColor ||
       ! CGCairoFontFunctionTable.text ||
       ! CGCairoFontFunctionTable.textBounds ||
       ! CGCairoFontFunctionTable.textMetrics)
   {
      printf( "basicText: NOT IMPLEMENTED\n");
      return( 1);
   }

   CGCairoFontFunctionTable.fontSize( cr, 16.0);
   CGCairoFontFunctionTable.textColor( cr, CGColorMake( 1.0, 1.0, 1.0, 1.0));
   adv = CGCairoFontFunctionTable.text( cr, CGPointMake( 20.0, 60.0), "Hello Cairo", (size_t) -1);
   bounds = CGCairoFontFunctionTable.textBounds( cr, CGPointMake( 20.0, 60.0), "Hello Cairo", (size_t) -1);
   metrics = CGCairoFontFunctionTable.textMetrics( cr);

   if( adv <= 0.0 || bounds.size <= 0.0 || metrics.lineHeight <= 0.0)
   {
      printf( "basicText: FAILED\n");
      return( 1);
   }
   printf( "basicText: OK\n");

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   /* cairo's toy font API and fontconfig behind it keep process-wide caches.
      Release them so a leak check only reports memory owned by this test. */
   cairo_debug_reset_static_data();
   FcFini();
   printf( "Path and basic text operations work!\n");
   return( 0);
}
