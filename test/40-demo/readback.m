#import <MulleCGCairo/MulleCGCairo.h>

#include <cairo/cairo.h>
#include <math.h>
#include <stdio.h>
#include <string.h>


static int   close_enough( float a, float b)
{
   return( fabs( (double) a - (double) b) < 0.01);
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
   if( ! _CGBitmapGetPixelRGBAFloatComponents( &bitmap, CGPixelPointMake( x, y), rgba))
   {
      fprintf( stderr, "readback: could not read %s pixel\n", what);
      return( 0);
   }

   if( ! close_enough( rgba[ 0], r) ||
       ! close_enough( rgba[ 1], g) ||
       ! close_enough( rgba[ 2], b) ||
       ! close_enough( rgba[ 3], a))
   {
      fprintf( stderr,
               "readback: unexpected %s pixel %f %f %f %f\n",
               what, rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      return( 0);
   }
   return( 1);
}


//
// The canvas is 8x8 and painted 50% red, so every pixel is straight RGBA
// (255, 0, 0, 128): premultiplied bytes would read back as (128, 0, 0, 128).
//
int   main( int argc, char *argv[])
{
   CGCairoBitmapContext   *context;
   struct CGBitmap         bitmap;
   struct CGBitmap         cropped;
   struct CGBitmap         null;
   CGPixelRect             rect;
   cairo_t                *cr;
   int                     rval;

   (void) argc;
   (void) argv;

   rval    = 1;
   context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( 8, 8)];
   if( ! context)
   {
      fprintf( stderr, "readback: could not create context\n");
      return( 1);
   }

   cr = [context cairoContext];
   cairo_set_operator( cr, CAIRO_OPERATOR_SOURCE);
   cairo_set_source_rgba( cr, 1.0, 0.0, 0.0, 0.5);
   cairo_paint( cr);

   rect.origin.x    = 0;
   rect.origin.y    = 0;
   rect.size.width  = 8;
   rect.size.height = 8;

   bitmap = [context readFramebufferBitmap:rect
                       framebufferBitmapType:CGFramebufferRGBABytes
                                   allocator:NULL];
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "readback: whole canvas read failed\n");
      return( 1);
   }

   if( CGBitmapGetEncoding( bitmap) != CGBitmapEncodingRGBABytes)
   {
      fprintf( stderr, "readback: wrong encoding %td\n", CGBitmapGetEncoding( bitmap));
      goto done;
   }

   if( bitmap.info.size.width != 8 || bitmap.info.size.height != 8)
   {
      fprintf( stderr, "readback: wrong size %d %d\n",
               (int) bitmap.info.size.width, (int) bitmap.info.size.height);
      goto done;
   }

   if( ! check_pixel( bitmap, 4, 4, 1.0, 0.0, 0.0, 0.5, "canvas"))
      goto done;

   // a sub rect must keep the pixels it names, not the top left corner
   rect.origin.x    = 2;
   rect.origin.y    = 3;
   rect.size.width  = 3;
   rect.size.height = 2;

   cropped = [context readFramebufferBitmap:rect
                        framebufferBitmapType:CGFramebufferRGBABytes
                                    allocator:NULL];
   if( CGBitmapIsNull( cropped))
   {
      fprintf( stderr, "readback: crop read failed\n");
      goto done;
   }

   if( cropped.info.size.width != 3 || cropped.info.size.height != 2)
   {
      fprintf( stderr, "readback: crop has wrong size %d %d\n",
               (int) cropped.info.size.width, (int) cropped.info.size.height);
      CGBitmapDone( cropped);
      goto done;
   }

   if( ! check_pixel( cropped, 1, 1, 1.0, 0.0, 0.0, 0.5, "cropped"))
   {
      CGBitmapDone( cropped);
      goto done;
   }
   CGBitmapDone( cropped);

   // a rect that runs off the canvas is clipped, not read behind the bitmap
   rect.origin.x    = 6;
   rect.origin.y    = 6;
   rect.size.width  = 10;
   rect.size.height = 10;

   cropped = [context readFramebufferBitmap:rect
                        framebufferBitmapType:CGFramebufferRGBABytes
                                    allocator:NULL];
   if( CGBitmapIsNull( cropped))
   {
      fprintf( stderr, "readback: clipped read failed\n");
      goto done;
   }

   if( cropped.info.size.width != 2 || cropped.info.size.height != 2)
   {
      fprintf( stderr, "readback: clipped read has wrong size %d %d\n",
               (int) cropped.info.size.width, (int) cropped.info.size.height);
      CGBitmapDone( cropped);
      goto done;
   }
   CGBitmapDone( cropped);

   // nothing there is not a black image
   rect.origin.x    = 100;
   rect.origin.y    = 100;
   rect.size.width  = 4;
   rect.size.height = 4;

   null = [context readFramebufferBitmap:rect
                     framebufferBitmapType:CGFramebufferRGBABytes
                                 allocator:NULL];
   if( ! CGBitmapIsNull( null))
   {
      fprintf( stderr, "readback: read outside the canvas was not null\n");
      CGBitmapDone( null);
      goto done;
   }

   // an unsupported bitmap type is refused instead of silently converted
   rect.origin.x    = 0;
   rect.origin.y    = 0;
   rect.size.width  = 1;
   rect.size.height = 1;

   null = [context readFramebufferBitmap:rect
                     framebufferBitmapType:CGFramebufferRGBAFloats
                                 allocator:NULL];
   if( ! CGBitmapIsNull( null))
   {
      fprintf( stderr, "readback: float readback was not refused\n");
      CGBitmapDone( null);
      goto done;
   }

   printf( "readback: OK\n");
   rval = 0;

done:
   CGBitmapDone( bitmap);
   return( rval);
}
