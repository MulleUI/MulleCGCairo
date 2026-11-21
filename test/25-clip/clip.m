//
// Path clipping on the Cairo backend: clip to a path, keep the path fillable,
// combine with a scissor, drop the clip through restore and resetClip.
//
#import <MulleCGCairo/MulleCGCairo.h>
#import <MulleCG/CGContext+Drawing.h>

#include <math.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#define W   64
#define H   64


static int   close_enough( float a, float b)
{
   return( fabs( (double) a - (double) b) < 0.02);
}


static int   check_pixel( struct CGBitmap bitmap,
                          int x,
                          int y,
                          float r,
                          float g,
                          float b,
                          float a,
                          char *what)
{
   float   rgba[ 4];

   memset( rgba, 0, sizeof( rgba));
   CGBitmapColorAverage1x1AtPoint( bitmap, x, y, rgba);

   if( ! close_enough( rgba[ 0], r) ||
       ! close_enough( rgba[ 1], g) ||
       ! close_enough( rgba[ 2], b) ||
       ! close_enough( rgba[ 3], a))
   {
      fprintf( stderr, "clip: unexpected %s pixel %f %f %f %f\n",
                       what, rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      return( 0);
   }
   return( 1);
}


// ( 32, 4) ( 60, 32) ( 32, 60) ( 4, 32), so the centre row is inside from 4 to 60
static void   diamond( CGContext *context)
{
   CGContextBeginPath( context);
   CGContextMoveTo( context, CGPointMake( 32.0, 4.0));
   CGContextLineTo( context, CGPointMake( 60.0, 32.0));
   CGContextLineTo( context, CGPointMake( 32.0, 60.0));
   CGContextLineTo( context, CGPointMake( 4.0, 32.0));
   CGContextClosePath( context);
}


static void   fill_canvas( CGContext *context, float r, float g, float b)
{
   CGContextFillColor( context, CGColorMake( r, g, b, 1.0));
   CGContextBeginPath( context);
   CGContextRect( context, CGRectMake( 0.0, 0.0, W, H));
   CGContextFill( context);
}


int   main( int argc, char *argv[])
{
   CGCairoBitmapContext   *context;
   struct CGBitmap         bitmap;
   char                    filename[ 64];

   (void) argc;
   (void) argv;

   context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( W, H)];
   if( ! context)
   {
      fprintf( stderr, "clip: could not create context\n");
      return( 1);
   }

   bitmap = [context bitmap];
   fill_canvas( context, 0.1, 0.1, 0.1);

   CGContextSave( context);
   {
      diamond( context);
      CGContextClip( context);

      // the clip preserves the path, so this fills the diamond and nothing else
      CGContextFillColor( context, CGColorMake( 1.0, 0.0, 0.0, 1.0));
      CGContextFill( context);

      if( ! check_pixel( bitmap, 32, 32, 1.0, 0.0, 0.0, 1.0, "centre") ||
          ! check_pixel( bitmap, 32, 12, 1.0, 0.0, 0.0, 1.0, "top") ||
          ! check_pixel( bitmap, 32, 52, 1.0, 0.0, 0.0, 1.0, "bottom") ||
          ! check_pixel( bitmap, 10, 10, 0.1, 0.1, 0.1, 1.0, "outside"))
         return( 1);

      // a scissor inside the clip must narrow it, not replace it
      CGContextSave( context);
      {
         CGContextScissor( context, CGRectMake( 0.0, 0.0, 32.0, 64.0));
         fill_canvas( context, 0.0, 0.0, 1.0);
      }
      CGContextRestore( context);

      if( ! check_pixel( bitmap, 20, 32, 0.0, 0.0, 1.0, 1.0, "scissored") ||
          ! check_pixel( bitmap, 44, 32, 1.0, 0.0, 0.0, 1.0, "right of scissor") ||
          ! check_pixel( bitmap, 10, 10, 0.1, 0.1, 0.1, 1.0, "outside scissor"))
         return( 1);
   }
   CGContextRestore( context);

   // restore drops the clip
   fill_canvas( context, 0.0, 1.0, 0.0);
   if( ! check_pixel( bitmap, 10, 10, 0.0, 1.0, 0.0, 1.0, "after restore") ||
       ! check_pixel( bitmap, 32, 32, 0.0, 1.0, 0.0, 1.0, "after restore, centre"))
      return( 1);

   // resetClip drops the path clip without a restore
   CGContextSave( context);
   {
      diamond( context);
      CGContextClip( context);
      CGContextResetClip( context);
      fill_canvas( context, 1.0, 1.0, 1.0);
   }
   CGContextRestore( context);

   if( ! check_pixel( bitmap, 10, 10, 1.0, 1.0, 1.0, 1.0, "after resetClip") ||
       ! check_pixel( bitmap, 32, 32, 1.0, 1.0, 1.0, 1.0, "after resetClip, centre"))
      return( 1);

   snprintf( filename, sizeof( filename), "/tmp/mulle-cgcairo-clip-%d.png", (int) getpid());
   if( ![context writePNGUTF8String:filename])
   {
      fprintf( stderr, "clip: could not write PNG\n");
      return( 1);
   }
   unlink( filename);

   printf( "clip: OK\n");
   return( 0);
}
