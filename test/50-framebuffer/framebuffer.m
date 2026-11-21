//
// The generic framebuffer contract on a Cairo context: -clearFramebuffer,
// -clearFramebufferWithColor: and -framebufferBitmap, all reached through the
// CGContext API and without a single cairo_* call in this file.
//
// The interesting property is the clip: a program that clears its canvas every
// frame expects the wipe to cover the whole canvas, even when the script (or
// the caller) left a scissor behind. A clear that honours a stale clip leaves
// the previous frame visible in the unscissored part.
//

#import <MulleCGCairo/MulleCGCairo.h>

#import <MulleCG/CGContext+Drawing.h>
#import <MulleCG/CGContext+CGFramebuffer.h>

#include <math.h>
#include <stdio.h>

#define W   16
#define H   16


static int   close_enough( float a, float b)
{
   return( fabs( (double) a - (double) b) < 0.01);
}


static int   check_pixel( CGCairoBitmapContext *context,
                          int x,
                          int y,
                          float r,
                          float g,
                          float b,
                          float a,
                          char *what)
{
   struct CGBitmap   bitmap;
   float             rgba[ 4];

   bitmap = [context framebufferBitmap];
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "framebuffer: could not take a screenshot\n");
      return( 0);
   }

   rgba[ 0] = rgba[ 1] = rgba[ 2] = rgba[ 3] = 0.0f;
   CGBitmapColorAverage1x1AtPoint( bitmap, (float) x, (float) y, rgba);
   CGBitmapDone( bitmap);

   if( ! close_enough( rgba[ 0], r) ||
       ! close_enough( rgba[ 1], g) ||
       ! close_enough( rgba[ 2], b) ||
       ! close_enough( rgba[ 3], a))
   {
      fprintf( stderr,
               "framebuffer: unexpected %s pixel %f %f %f %f\n",
               what, rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      return( 0);
   }
   return( 1);
}


static void   fill( CGCairoBitmapContext *context, CGColor color)
{
   CGContextFillColor( context, color);
   CGContextBeginPath( context);
   CGContextRect( context, CGRectMake( 0.0, 0.0, W, H));
   CGContextFill( context);
}


int   main( int argc, char *argv[])
{
   CGCairoBitmapContext   *context;
   struct CGBitmap         bitmap;

   (void) argc;
   (void) argv;

   context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( W, H)];
   if( ! context)
   {
      fprintf( stderr, "framebuffer: could not create context\n");
      return( 1);
   }

   fill( context, CGColorMake( 1.0, 0.0, 0.0, 1.0));
   if( ! check_pixel( context, 8, 8, 1.0, 0.0, 0.0, 1.0, "drawn"))
      return( 1);
   printf( "draw: OK\n");

   //
   // a scissor that is never reset, as a script that forgets it would leave it
   //
   CGContextScissor( context, CGRectMake( 0.0, 0.0, 4.0, 4.0));

   [context clearFramebuffer];
   if( ! check_pixel( context, 8, 8, 0.0, 0.0, 0.0, 1.0, "cleared"))
      return( 1);
   printf( "clear default: OK\n");

   fill( context, CGColorMake( 0.0, 1.0, 0.0, 1.0));
   [context clearFramebufferWithColor:CGColorMake( 0.0, 0.0, 1.0, 1.0)];
   if( ! check_pixel( context, 8, 8, 0.0, 0.0, 1.0, 1.0, "recolored"))
      return( 1);
   printf( "clear color: OK\n");

   //
   // the scissor stays set on purpose above, but a fill that is meant to cover
   // the canvas has to say so: reset it before drawing the green
   //
   CGContextScissor( context, CGRectMake( 0.0, 0.0, W, H));

   //
   // the screenshot is a copy of the whole canvas, not a view of the surface
   //
   fill( context, CGColorMake( 0.0, 1.0, 0.0, 1.0));
   bitmap = [context framebufferBitmap];
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "framebuffer: no screenshot\n");
      return( 1);
   }

   if( bitmap.info.size.width != W || bitmap.info.size.height != H)
   {
      fprintf( stderr, "framebuffer: screenshot has wrong size %d %d\n",
               (int) bitmap.info.size.width, (int) bitmap.info.size.height);
      CGBitmapDone( bitmap);
      return( 1);
   }

   if( CGBitmapGetEncoding( bitmap) != CGBitmapEncodingRGBABytes)
   {
      fprintf( stderr, "framebuffer: screenshot is not RGBA\n");
      CGBitmapDone( bitmap);
      return( 1);
   }

   //
   // drawing into the canvas after the screenshot must not change it
   //
   [context clearFramebuffer];
   {
      float   rgba[ 4];

      rgba[ 0] = rgba[ 1] = rgba[ 2] = rgba[ 3] = 0.0f;
      CGBitmapColorAverage1x1AtPoint( bitmap, 8.0f, 8.0f, rgba);
      if( ! close_enough( rgba[ 0], 0.0) ||
          ! close_enough( rgba[ 1], 1.0) ||
          ! close_enough( rgba[ 2], 0.0) ||
          ! close_enough( rgba[ 3], 1.0))
      {
         fprintf( stderr, "framebuffer: screenshot changed with the canvas %f %f %f %f\n",
                  rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
         CGBitmapDone( bitmap);
         return( 1);
      }
   }
   CGBitmapDone( bitmap);

   printf( "framebufferBitmap: OK %dx%d\n", W, H);
   return( 0);
}
