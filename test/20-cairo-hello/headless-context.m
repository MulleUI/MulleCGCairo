#import <MulleCGCairo/MulleCGCairo.h>
#import <MulleCG/CGContext+Drawing.h>
#include <math.h>
#include <stdio.h>
#include <unistd.h>

#define W   8
#define H   8


static int   close_enough( float a, float b)
{
   return( fabs( (double) a - (double) b) < 0.01);
}


static int   matches_red( float rgba[ 4])
{
   return( close_enough( rgba[ 0], 1.0) &&
           close_enough( rgba[ 1], 0.0) &&
           close_enough( rgba[ 2], 0.0) &&
           close_enough( rgba[ 3], 0.5));
}


int   main( int argc, char *argv[])
{
   CGCairoBitmapContext   *context;
   struct CGBitmap        bitmap;
   struct CGBitmap        loaded;
   char                   filename[ 64];
   float                  rgba[ 4];

   (void) argc;
   (void) argv;

   context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( W, H)];
   if( ! context)
   {
      fprintf( stderr, "cairo-headless: could not create context\n");
      return( 1);
   }

   CGContextFillColor( context, CGColorMake( 1.0, 0.0, 0.0, 0.5));
   CGContextBeginPath( context);
   CGContextRect( context, CGRectMake( 0.0, 0.0, W, H));
   CGContextFill( context);

   bitmap = [context bitmap];
   if( CGBitmapGetEncoding( bitmap) != CGBitmapEncodingNativeARGB32)
   {
      fprintf( stderr, "cairo-headless: wrong bitmap encoding\n");
      return( 1);
   }

   CGBitmapColorAverage1x1AtPoint( bitmap, 4.0, 4.0, rgba);
   if( ! matches_red( rgba))
   {
      fprintf( stderr, "cairo-headless: unexpected pixel %f %f %f %f\n",
                       rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      return( 1);
   }

   snprintf( filename, sizeof( filename), "/tmp/mulle-cgcairo-headless-%d.png", (int) getpid());
   if( ![context writePNGUTF8String:filename])
   {
      fprintf( stderr, "cairo-headless: could not write PNG\n");
      return( 1);
   }

   CGBitmapInitWithContentsOfFile( &loaded, filename);
   unlink( filename);
   if( CGBitmapIsNull( loaded))
   {
      fprintf( stderr, "cairo-headless: could not read PNG\n");
      return( 1);
   }

   CGBitmapColorAverage1x1AtPoint( loaded, 4.0, 4.0, rgba);
   CGBitmapDone( loaded);
   if( ! matches_red( rgba))
   {
      fprintf( stderr, "cairo-headless: unexpected PNG pixel %f %f %f %f\n",
                       rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      return( 1);
   }

   if( ![context resizeToPixelSize:CGPixelSizeMake( 16, 16)])
   {
      fprintf( stderr, "cairo-headless: could not resize context\n");
      return( 1);
   }

   bitmap = [context bitmap];
   if( bitmap.info.size.width != 16 || bitmap.info.size.height != 16)
   {
      fprintf( stderr, "cairo-headless: resize produced wrong bitmap size\n");
      return( 1);
   }

   CGContextFillColor( context, CGColorMake( 0.0, 1.0, 0.0, 1.0));
   CGContextBeginPath( context);
   CGContextRect( context, CGRectMake( 0.0, 0.0, 16, 16));
   CGContextFill( context);

   CGBitmapColorAverage1x1AtPoint( bitmap, 8.0, 8.0, rgba);
   if( ! close_enough( rgba[ 0], 0.0) ||
       ! close_enough( rgba[ 1], 1.0) ||
       ! close_enough( rgba[ 2], 0.0) ||
       ! close_enough( rgba[ 3], 1.0))
   {
      fprintf( stderr, "cairo-headless: unexpected post-resize pixel %f %f %f %f\n",
                       rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      return( 1);
   }

   printf( "cairo-headless: ok\n");
   return( 0);
}
