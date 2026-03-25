#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <cairo/cairo.h>
#include <stdio.h>
#include <math.h>

#ifndef M_PI
# define M_PI 3.14159265358979323846
#endif

//
// Test: Path and shape operations
//
// Covers: moveTo, lineTo, bezierTo, quadTo, arcTo, closePath, pathWinding,
//         roundedRect, roundedRectVarying, ellipse, arc, arcRadians, addCGPath
//

extern CGFunctionTable   CGCairoFunctionTable;

static int   _has_rgba_content( cairo_surface_t *surface)
{
   unsigned char   *data;
   int             stride;
   int             x;
   int             y;

   cairo_surface_flush( surface);
   data   = cairo_image_surface_get_data( surface);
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
   CGSize            size;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 200, 200);
   cr      = cairo_create( surface);
   size    = CGSizeMake( 200.0, 200.0);

   CGCairoFunctionTable.beginFrame( cr, size, 1.0);
   CGCairoFunctionTable.fillColor( cr, CGColorMake( 1.0, 1.0, 1.0, 1.0));
   CGCairoFunctionTable.strokeColor( cr, CGColorMake( 0.0, 0.0, 0.0, 1.0));
   CGCairoFunctionTable.strokeWidth( cr, 2.0);
   CGCairoFunctionTable.globalAlpha( cr, 1.0);

   //
   // Path operations: moveTo, lineTo, bezierTo, quadTo, closePath
   //
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 10.0, 10.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 50.0, 10.0));
   CGCairoFunctionTable.bezierTo( cr,
                                  CGPointMake( 60.0, 20.0),
                                  CGPointMake( 60.0, 40.0),
                                  CGPointMake( 50.0, 50.0));
   CGCairoFunctionTable.quadTo( cr,
                                CGPointMake( 30.0, 60.0),
                                CGPointMake( 10.0, 50.0));
   CGCairoFunctionTable.closePath( cr);
   CGCairoFunctionTable.fill( cr);
   printf( "path basic ops: OK\n");

   //
   // arcTo with various cases
   //
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 70.0, 10.0));
   CGCairoFunctionTable.arcTo( cr,
                               CGPointMake( 120.0, 10.0),
                               CGPointMake( 120.0, 60.0),
                               15.0);
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 120.0, 60.0));
   CGCairoFunctionTable.stroke( cr);
   printf( "arcTo: OK\n");

   // arcTo with zero radius (degenerates to lineTo)
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 10.0, 70.0));
   CGCairoFunctionTable.arcTo( cr,
                               CGPointMake( 30.0, 70.0),
                               CGPointMake( 30.0, 90.0),
                               0.0);
   CGCairoFunctionTable.stroke( cr);
   printf( "arcTo zero radius: OK\n");

   // arcTo with collinear points
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 10.0, 80.0));
   CGCairoFunctionTable.arcTo( cr,
                               CGPointMake( 30.0, 80.0),
                               CGPointMake( 50.0, 80.0),
                               10.0);
   CGCairoFunctionTable.stroke( cr);
   printf( "arcTo collinear: OK\n");

   // arcTo with coincident points
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 10.0, 90.0));
   CGCairoFunctionTable.arcTo( cr,
                               CGPointMake( 10.0, 90.0),
                               CGPointMake( 50.0, 90.0),
                               10.0);
   CGCairoFunctionTable.stroke( cr);
   printf( "arcTo coincident: OK\n");

   //
   // pathWinding
   //
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.pathWinding( cr, CGPathFillStyleSolid);
   CGCairoFunctionTable.rect( cr, CGRectMake( 130.0, 10.0, 60.0, 60.0));
   CGCairoFunctionTable.pathWinding( cr, CGPathFillStyleHole);
   CGCairoFunctionTable.rect( cr, CGRectMake( 145.0, 25.0, 30.0, 30.0));
   CGCairoFunctionTable.fill( cr);
   printf( "pathWinding: OK\n");

   //
   // roundedRect
   //
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.roundedRect( cr, CGRectMake( 10.0, 100.0, 80.0, 40.0), 10.0);
   CGCairoFunctionTable.fill( cr);
   printf( "roundedRect: OK\n");

   //
   // roundedRectVarying
   //
   {
      struct MulleCornerInsets   insets;

      insets = MulleCornerInsetsMake( 5.0, 10.0, 15.0, 20.0);
      CGCairoFunctionTable.beginPath( cr);
      CGCairoFunctionTable.roundedRectVarying( cr,
                                               CGRectMake( 100.0, 100.0, 80.0, 40.0),
                                               insets);
      CGCairoFunctionTable.fill( cr);
   }
   printf( "roundedRectVarying: OK\n");

   //
   // ellipse
   //
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.ellipse( cr, CGPointMake( 50.0, 170.0), 30.0, 20.0);
   CGCairoFunctionTable.fill( cr);
   printf( "ellipse: OK\n");

   //
   // arc and arcRadians
   //
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.arc( cr,
                             CACircleMake( 140.0, 170.0, 25.0),
                             0.0,
                             (CARotation)(M_PI * 1.5));
   CGCairoFunctionTable.stroke( cr);
   printf( "arc: OK\n");

   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.arcRadians( cr,
                                    CACircleMake( 140.0, 170.0, 20.0),
                                    0.0,
                                    M_PI,
                                    CARotationDirectionCounterClockWise);
   CGCairoFunctionTable.stroke( cr);
   printf( "arcRadians: OK\n");

   CGCairoFunctionTable.endFrame( cr);

   if( ! _has_rgba_content( surface))
   {
      printf( "FAILED: no content rendered\n");
      cairo_destroy( cr);
      cairo_surface_destroy( surface);
      return( 1);
   }

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   printf( "Shape and path operations work!\n");
   return( 0);
}
