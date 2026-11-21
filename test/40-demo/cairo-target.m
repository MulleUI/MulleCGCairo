#import <MulleCGCairo/MulleCGCairo.h>
#include <cairo/cairo.h>
#include <math.h>
#include <stdio.h>
#include <sys/stat.h>


static int   close_enough( float a, float b)
{
   return( fabs( (double) a - (double) b) < 0.01);
}


int   main( int argc, char *argv[])
{
   struct CGCairoTarget   target;
   struct CGBitmap        bitmap;
   struct CGBitmap        loaded;
   cairo_t                *cr;
   CGPixelPoint           point;
   float                  rgba[ 4];

   (void) argc;
   (void) argv;

   mkdir( "frames", 0755);

   if( CGCairoTargetInit( &target, CGPixelSizeMake( 8, 8), NULL))
   {
      fprintf( stderr, "cairo-target: could not create target\n");
      return( 1);
   }

   bitmap = CGCairoTargetGetBitmap( &target);
   if( CGBitmapGetEncoding( bitmap) != CGBitmapEncodingNativeARGB32)
   {
      fprintf( stderr, "cairo-target: wrong encoding\n");
      CGCairoTargetDone( &target);
      return( 1);
   }

   cr = CGCairoTargetGetCairoContext( &target);
   cairo_set_operator( cr, CAIRO_OPERATOR_SOURCE);
   cairo_set_source_rgba( cr, 1.0, 0.0, 0.0, 0.5);
   cairo_paint( cr);
   CGCairoTargetFlush( &target);

   point = CGPixelPointMake( 4, 4);
   if( ! _CGBitmapGetPixelRGBAFloatComponents( &bitmap, point, rgba))
   {
      fprintf( stderr, "cairo-target: could not read pixel\n");
      CGCairoTargetDone( &target);
      return( 1);
   }

   if( ! close_enough( rgba[ 0], 1.0) ||
       ! close_enough( rgba[ 1], 0.0) ||
       ! close_enough( rgba[ 2], 0.0) ||
       ! close_enough( rgba[ 3], 0.5))
   {
      fprintf( stderr, "cairo-target: unexpected unpremultiplied pixel %f %f %f %f\n",
                       rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      CGCairoTargetDone( &target);
      return( 1);
   }

   if( CGCairoTargetWritePNGFile( &target, "frames/cairo-target.png"))
   {
      fprintf( stderr, "cairo-target: could not write PNG\n");
      CGCairoTargetDone( &target);
      return( 1);
   }

   CGBitmapInitWithContentsOfFile( &loaded, "frames/cairo-target.png");
   if( CGBitmapIsNull( loaded))
   {
      fprintf( stderr, "cairo-target: could not read PNG\n");
      CGCairoTargetDone( &target);
      return( 1);
   }

   CGBitmapColorAverage1x1AtPoint( loaded, 4.0, 4.0, rgba);
   if( ! close_enough( rgba[ 0], 1.0) ||
       ! close_enough( rgba[ 1], 0.0) ||
       ! close_enough( rgba[ 2], 0.0) ||
       ! close_enough( rgba[ 3], 0.5))
   {
      fprintf( stderr, "cairo-target: unexpected PNG pixel %f %f %f %f\n",
                       rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      CGBitmapDone( loaded);
      CGCairoTargetDone( &target);
      return( 1);
   }

   CGBitmapDone( loaded);
   CGCairoTargetDone( &target);

   printf( "cairo-target: ok\n");
   return( 0);
}
