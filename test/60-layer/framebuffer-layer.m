//
// The generic framebuffer contract on a real layer, not on a bare CGContext.
//
// A layer consumer clears the canvas with -[CGContext clearFramebuffer] and
// screenshots it with -readFramebufferBitmap: over -[CALayer canvas]. Both
// calls see a context that a CGGraphicsLayer has just drawn into, so a clip the
// layer (or a script running underneath it) leaves behind must not shrink the
// wipe, and the screenshot must follow the layer canvas and not the framebuffer.
//
// Everything here goes through the layer pipeline - renderInContext: applies
// the layer geometry, the scissor and the state reset - and through the
// backend-neutral CGContext calls. No cairo_* call in this file.
//

#import <MulleCGCairo/MulleCGCairo.h>
#import <MulleGraphics/MulleGraphics.h>

#import <MulleCG/CGContext+CGFramebuffer.h>
#import <MulleCG/CGContext+Drawing.h>

#include <math.h>
#include <stdio.h>

#define W   16
#define H   16


//
// A layer that paints its canvas and can leave a scissor behind, the way a
// script that clipped itself and never reset it would.
//
@interface SlateLayer : CGGraphicsLayer
{
   CGColor   _color;
   CGRect    _leftoverScissor;
   BOOL      _leavesScissor;
}

- (void) setColor:(CGColor) color;
- (void) setLeftoverScissor:(CGRect) scissor;

@end


@implementation SlateLayer

- (void) setColor:(CGColor) color
{
   _color = color;
}


- (void) setLeftoverScissor:(CGRect) scissor
{
   _leftoverScissor = scissor;
   _leavesScissor   = YES;
}


- (BOOL) drawInContext:(CGContext *) context
{
   if( ![super drawInContext:context])
      return( NO);

   CGContextFillColor( context, _color);
   CGContextBeginPath( context);
   CGContextRect( context, [self canvas]);
   CGContextFill( context);

   if( _leavesScissor)
      CGContextScissor( context, _leftoverScissor);

   return( YES);
}

@end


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

   rgba[ 0] = rgba[ 1] = rgba[ 2] = rgba[ 3] = 0.0f;
   CGBitmapColorAverage1x1AtPoint( bitmap, (float) x, (float) y, rgba);

   if( ! close_enough( rgba[ 0], r) ||
       ! close_enough( rgba[ 1], g) ||
       ! close_enough( rgba[ 2], b) ||
       ! close_enough( rgba[ 3], a))
   {
      fprintf( stderr,
               "layer: unexpected %s pixel %f %f %f %f\n",
               what, rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      return( 0);
   }
   return( 1);
}


//
// the layer canvas as straight RGBA in a bitmap the caller owns, which is how
// a movie frame or a snapshot gets its pixels out of the layer
//
static struct CGBitmap   screenshot( CGContext *context, CALayer *layer)
{
   CGRect   canvas;

   canvas = [layer canvas];
   return( [context readFramebufferBitmap:CGPixelRectMake( 0, 0,
                                                           (NSInteger) canvas.size.width,
                                                           (NSInteger) canvas.size.height)
                  framebufferBitmapType:CGFramebufferRGBABytes
                              allocator:NULL]);
}


int   main( int argc, char *argv[])
{
   CGCairoBitmapContext   *context;
   SlateLayer             *layer;
   SlateLayer             *small;
   struct CGBitmap         bitmap;
   struct CGBitmap         copy;
   CGRect                  canvas;

   (void) argc;
   (void) argv;

   context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( W, H)];
   if( ! context)
   {
      fprintf( stderr, "layer: could not create context\n");
      return( 1);
   }

   //
   // a full canvas layer, which leaves a 4x4 scissor behind
   //
   layer = [SlateLayer layerWithFrame:CGRectMake( 0, 0, W, H)];
   [layer setColor:CGColorMake( 1.0, 0.0, 0.0, 1.0)];
   [layer setLeftoverScissor:CGRectMake( 0.0, 0.0, 4.0, 4.0)];

   [layer renderInContext:context];

   canvas = [layer canvas];
   if( canvas.size.width != W || canvas.size.height != H)
   {
      fprintf( stderr, "layer: canvas is not the frame %d %d\n",
               (int) canvas.size.width, (int) canvas.size.height);
      return( 1);
   }

   bitmap = screenshot( context, layer);
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "layer: no screenshot\n");
      return( 1);
   }
   if( ! check_pixel( bitmap, W / 2, H / 2, 1.0, 0.0, 0.0, 1.0, "drawn"))
   {
      CGBitmapDone( bitmap);
      return( 1);
   }
   CGBitmapDone( bitmap);
   printf( "renderInContext: OK\n");

   //
   // the layer drew, so the canvas is dirty and the scissor from its last
   // draw is still set. A clear that honours it leaves the frame visible
   // outside the 4x4 square.
   //
   [context clearFramebuffer];

   bitmap = screenshot( context, layer);
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "layer: no screenshot after clear\n");
      return( 1);
   }
   if( ! check_pixel( bitmap, W / 2, H / 2, 0.0, 0.0, 0.0, 1.0, "cleared"))
   {
      CGBitmapDone( bitmap);
      return( 1);
   }
   if( ! check_pixel( bitmap, 1, 1, 0.0, 0.0, 0.0, 1.0, "cleared scissored"))
   {
      CGBitmapDone( bitmap);
      return( 1);
   }
   CGBitmapDone( bitmap);
   printf( "clearFramebuffer: OK\n");

   //
   // draw again and take the screenshot the movie/snapshot path takes
   //
   [layer renderInContext:context];

   bitmap = screenshot( context, layer);
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "layer: no screenshot of the layer\n");
      return( 1);
   }

   if( bitmap.info.size.width != W || bitmap.info.size.height != H)
   {
      fprintf( stderr, "layer: screenshot has wrong size %d %d\n",
               (int) bitmap.info.size.width, (int) bitmap.info.size.height);
      CGBitmapDone( bitmap);
      return( 1);
   }

   if( CGBitmapGetEncoding( bitmap) != CGBitmapEncodingRGBABytes)
   {
      fprintf( stderr, "layer: screenshot is not RGBA\n");
      CGBitmapDone( bitmap);
      return( 1);
   }

   if( ! check_pixel( bitmap, W / 2, H / 2, 1.0, 0.0, 0.0, 1.0, "screenshot"))
   {
      CGBitmapDone( bitmap);
      return( 1);
   }
   printf( "layer screenshot: OK %dx%d\n", W, H);

   //
   // the screenshot is a copy: wiping the canvas must not change it
   //
   [context clearFramebuffer];
   if( ! check_pixel( bitmap, W / 2, H / 2, 1.0, 0.0, 0.0, 1.0, "screenshot copy"))
   {
      CGBitmapDone( bitmap);
      return( 1);
   }
   CGBitmapDone( bitmap);
   printf( "screenshot is a copy: OK\n");

   //
   // the screenshot follows the layer canvas, not the framebuffer: a layer
   // smaller than the context gives a smaller image, which is what a movie
   // writer relies on when its canvas and its output size differ
   //
   small = [SlateLayer layerWithFrame:CGRectMake( 0, 0, 12, 10)];
   [small setColor:CGColorMake( 0.0, 0.0, 1.0, 1.0)];
   [small renderInContext:context];

   copy = screenshot( context, small);
   if( CGBitmapIsNull( copy))
   {
      fprintf( stderr, "layer: no screenshot of the small layer\n");
      return( 1);
   }

   if( copy.info.size.width != 12 || copy.info.size.height != 10)
   {
      fprintf( stderr, "layer: canvas screenshot is %dx%d, not 12x10\n",
               (int) copy.info.size.width, (int) copy.info.size.height);
      CGBitmapDone( copy);
      return( 1);
   }

   if( ! check_pixel( copy, 6, 5, 0.0, 0.0, 1.0, 1.0, "canvas sized"))
   {
      CGBitmapDone( copy);
      return( 1);
   }
   CGBitmapDone( copy);
   printf( "canvas sized screenshot: OK 12x10\n");

   return( 0);
}
