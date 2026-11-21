//
// Cairo demo: the normal MulleCG drawing API, backed by a headless Cairo
// context. No window, OS graphics context, GL, or NanoVG is involved.
//
//   CGCairoBitmapContext
//       -> CGCairoTarget
//           -> CGBitmap (native ARGB32)
//       -> CGBitmapWriteToPNGFile
//
#import "import-private.h"
#import "CGCairoBitmapContext.h"

#import <MulleCG/CGContext+Drawing.h>

#include <math.h>
#include <stdio.h>
#include <sys/stat.h>

#ifndef M_PI
# define M_PI   3.14159265358979323846
#endif

#define W       160
#define H       160
#define FRAMES  30
#define RADIUS  56.0


static void   draw_triangle( CGContext *context, double angle)
{
   double   halfBase;

   halfBase = RADIUS * 0.75;

   CGContextSave( context);
   {
      CGContextTranslate( context, CGPointMake( W / 2.0, H / 2.0));
      CGContextRotate( context, angle);

      CGContextBeginPath( context);
      CGContextMoveTo( context, CGPointMake( 0.0, -RADIUS));
      CGContextLineTo( context, CGPointMake( halfBase, RADIUS * 0.5));
      CGContextLineTo( context, CGPointMake( -halfBase, RADIUS * 0.5));
      CGContextClosePath( context);

      CGContextFillColor( context, CGColorMake( 1.0, 0.0, 0.0, 1.0));
      CGContextFill( context);
   }
   CGContextRestore( context);
}


int   main( int argc, char *argv[])
{
   CGCairoBitmapContext   *context;
   char                   filename[ 256 ];
   double                 angle;
   int                    i;

   (void) argc;
   (void) argv;

   mkdir( "frames", 0755);

   context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( W, H)
                                         nameUTF8String:"cairo-headless"];
   if( ! context)
   {
      fprintf( stderr, "cairo-headless: could not create context\n");
      return( 1);
   }

   for( i = 0; i < FRAMES; i++)
   {
      angle = 2.0 * M_PI * (double) i / (double) FRAMES;

      CGContextFillColor( context, CGColorMake( 0.08, 0.09, 0.12, 1.0));
      CGContextBeginPath( context);
      CGContextRect( context, CGRectMake( 0, 0, W, H));
      CGContextFill( context);

      draw_triangle( context, angle);

      snprintf( filename, sizeof( filename), "frames/cairo-headless-%02d.png", i);
      if( ![context writePNGUTF8String:filename])
      {
         fprintf( stderr, "cairo-headless: could not write %s\n", filename);
         return( 1);
      }
   }

   printf( "cairo-headless: wrote %d frames\n", FRAMES);
   return( 0);
}
