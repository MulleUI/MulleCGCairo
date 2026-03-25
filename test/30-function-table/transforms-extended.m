#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <cairo/cairo.h>
#include <stdio.h>
#include <math.h>

#ifndef M_PI
# define M_PI 3.14159265358979323846
#endif

//
// Test: Transform operations (extended)
//
// Covers: skewX, skewY, transform, currentTransform
//

extern CGFunctionTable   CGCairoFunctionTable;

int main( int argc, char *argv[])
{
   cairo_surface_t      *surface;
   cairo_t              *cr;
   CGSize               size;
   CGAffineTransform    xform;
   CGAffineTransform    result;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 128, 128);
   cr      = cairo_create( surface);
   size    = CGSizeMake( 128.0, 128.0);

   CGCairoFunctionTable.beginFrame( cr, size, 1.0);

   //
   // skewX
   //
   CGCairoFunctionTable.resetTransform( cr);
   CGCairoFunctionTable.skewX( cr, (CAAngle)(M_PI / 6.0));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 10.0, 10.0, 30.0, 30.0));
   CGCairoFunctionTable.fillColor( cr, CGColorMake( 1.0, 0.0, 0.0, 1.0));
   CGCairoFunctionTable.globalAlpha( cr, 1.0);
   CGCairoFunctionTable.fill( cr);
   printf( "skewX: OK\n");

   //
   // skewY
   //
   CGCairoFunctionTable.resetTransform( cr);
   CGCairoFunctionTable.skewY( cr, (CAAngle)(M_PI / 6.0));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 50.0, 10.0, 30.0, 30.0));
   CGCairoFunctionTable.fill( cr);
   printf( "skewY: OK\n");

   //
   // transform with explicit matrix
   //
   CGCairoFunctionTable.resetTransform( cr);
   xform = CGAffineTransformMake( 1.0, 0.0, 0.0, 1.0, 20.0, 20.0);
   CGCairoFunctionTable.transform( cr, &xform);
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 0.0, 50.0, 30.0, 30.0));
   CGCairoFunctionTable.fill( cr);
   printf( "transform: OK\n");

   //
   // currentTransform
   //
   result = CGCairoFunctionTable.currentTransform( cr);
   printf( "currentTransform tx: %s\n",
           (result.tx >= 19.0 && result.tx <= 21.0) ? "OK" : "FAIL");

   CGCairoFunctionTable.endFrame( cr);

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   printf( "Extended transform operations work!\n");
   return( 0);
}
