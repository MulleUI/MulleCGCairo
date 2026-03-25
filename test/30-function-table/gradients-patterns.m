#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <cairo/cairo.h>
#include <stdio.h>

//
// Test: Gradient stroke variants and box gradients
//
// Covers: setStrokeLinearGradient, setFillBoxGradient, setStrokeBoxGradient,
//         setFillRadialGradient, setStrokeRadialGradient,
//         setStrokeImagePattern, setFillImagePattern (with created image)
//

extern CGFunctionTable   CGCairoFunctionTable;

int main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   CGSize            size;
   CGTextureID       texID;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 200, 200);
   cr      = cairo_create( surface);
   size    = CGSizeMake( 200.0, 200.0);

   CGCairoFunctionTable.beginFrame( cr, size, 1.0);
   CGCairoFunctionTable.globalAlpha( cr, 1.0);
   CGCairoFunctionTable.strokeWidth( cr, 4.0);

   //
   // setStrokeLinearGradient
   //
   CGCairoFunctionTable.setStrokeLinearGradient( cr,
                                                 CGPointMake( 10.0, 10.0),
                                                 CGPointMake( 90.0, 10.0),
                                                 CGColorMake( 1.0, 0.0, 0.0, 1.0),
                                                 CGColorMake( 0.0, 0.0, 1.0, 1.0));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 10.0, 10.0, 80.0, 30.0));
   CGCairoFunctionTable.stroke( cr);
   printf( "setStrokeLinearGradient: OK\n");

   //
   // setFillBoxGradient
   //
   CGCairoFunctionTable.setFillBoxGradient( cr,
                                            CGRectMake( 10.0, 50.0, 80.0, 40.0),
                                            8.0,
                                            CGColorMake( 0.0, 0.5, 1.0, 1.0),
                                            10.0,
                                            CGColorMake( 0.0, 0.0, 0.0, 0.2));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 10.0, 50.0, 80.0, 40.0));
   CGCairoFunctionTable.fill( cr);
   printf( "setFillBoxGradient: OK\n");

   //
   // setStrokeBoxGradient
   //
   CGCairoFunctionTable.setStrokeBoxGradient( cr,
                                              CGRectMake( 100.0, 50.0, 80.0, 40.0),
                                              6.0,
                                              CGColorMake( 1.0, 1.0, 0.0, 1.0),
                                              8.0,
                                              CGColorMake( 0.0, 0.0, 0.0, 0.1));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 100.0, 50.0, 80.0, 40.0));
   CGCairoFunctionTable.stroke( cr);
   printf( "setStrokeBoxGradient: OK\n");

   //
   // setFillRadialGradient
   //
   CGCairoFunctionTable.setFillRadialGradient( cr,
                                               CACircleMake( 50.0, 120.0, 30.0),
                                               CGColorMake( 0.0, 0.0, 0.0, 0.2),
                                               5.0,
                                               CGColorMake( 1.0, 0.0, 0.0, 1.0));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 10.0, 100.0, 80.0, 40.0));
   CGCairoFunctionTable.fill( cr);
   printf( "setFillRadialGradient: OK\n");

   //
   // setStrokeRadialGradient
   //
   CGCairoFunctionTable.setStrokeRadialGradient( cr,
                                                 CACircleMake( 140.0, 120.0, 30.0),
                                                 CGColorMake( 0.0, 1.0, 0.0, 1.0),
                                                 5.0,
                                                 CGColorMake( 0.0, 0.0, 0.0, 0.2));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 100.0, 100.0, 80.0, 40.0));
   CGCairoFunctionTable.stroke( cr);
   printf( "setStrokeRadialGradient: OK\n");

   //
   // Image pattern: create RGBA image, then use as fill and stroke pattern
   //
   {
      unsigned char   rgba[ 4 * 4 * 4];
      int             i;

      for( i = 0; i < 4 * 4; i++)
      {
         rgba[ i * 4 + 0] = 255;
         rgba[ i * 4 + 1] = 128;
         rgba[ i * 4 + 2] = 0;
         rgba[ i * 4 + 3] = 255;
      }
      texID = CGCairoFunctionTable.createImageRGBA( cr, 4, 4, 0, rgba);
      if( texID > 0)
      {
         CGCairoFunctionTable.setFillImagePattern( cr,
                                                   texID,
                                                   CGRectMake( 10.0, 150.0, 80.0, 40.0),
                                                   0.0,
                                                   1.0);
         CGCairoFunctionTable.beginPath( cr);
         CGCairoFunctionTable.rect( cr, CGRectMake( 10.0, 150.0, 80.0, 40.0));
         CGCairoFunctionTable.fill( cr);
         printf( "setFillImagePattern: OK\n");

         CGCairoFunctionTable.setStrokeImagePattern( cr,
                                                     texID,
                                                     CGRectMake( 100.0, 150.0, 80.0, 40.0),
                                                     0.0,
                                                     1.0);
         CGCairoFunctionTable.beginPath( cr);
         CGCairoFunctionTable.rect( cr, CGRectMake( 100.0, 150.0, 80.0, 40.0));
         CGCairoFunctionTable.stroke( cr);
         printf( "setStrokeImagePattern: OK\n");

         CGCairoFunctionTable.deleteImage( cr, texID);
      }
      else
         printf( "createImageRGBA failed, skipping image pattern tests\n");
   }

   CGCairoFunctionTable.endFrame( cr);

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   printf( "Gradient and pattern operations work!\n");
   return( 0);
}
