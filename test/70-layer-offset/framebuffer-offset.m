//
// The layer canvas has a geometry of its own: a layer's frame is where it sits
// in the framebuffer, its bounds/canvas is the coordinate space its draw code
// works in, and the two only coincide for a layer at the origin. This pins what
// the drawing pipeline does in both cases, and what a screenshot taken over
// -[CALayer canvas] gives back.
//
// A consumer that reads (0,0,canvas.size) instead of the layer frame crops the
// framebuffer corner as soon as the layer is not at the framebuffer origin, and
// reads the wrong area as soon as canvas and frame differ in size. The offset
// case pins both sides of that: the canvas-anchored read of an offset layer is
// empty, the frame-anchored read holds the layer.
//

#import <MulleCGCairo/MulleCGCairo.h>
#import <MulleGraphics/MulleGraphics.h>

#import <MulleCG/CGContext+CGFramebuffer.h>
#import <MulleCG/CGContext+Drawing.h>

#include <math.h>
#include <stdio.h>

#define W   16
#define H   16


@interface OffsetLayer : CGGraphicsLayer
{
   CGColor   _color;
}

- (void) setColor:(CGColor) color;

@end


@implementation OffsetLayer

- (void) setColor:(CGColor) color
{
   _color = color;
}


- (BOOL) drawInContext:(CGContext *) context
{
   if( ![super drawInContext:context])
      return( NO);

   CGContextFillColor( context, _color);
   CGContextBeginPath( context);
   CGContextRect( context, [self canvas]);
   CGContextFill( context);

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
               "layer offset: unexpected %s pixel %f %f %f %f\n",
               what, rgba[ 0], rgba[ 1], rgba[ 2], rgba[ 3]);
      return( 0);
   }
   return( 1);
}


static struct CGBitmap   whole_canvas( CGContext *context)
{
   return( [context readFramebufferBitmap:CGPixelRectMake( 0, 0, W, H)
                  framebufferBitmapType:CGFramebufferRGBABytes
                              allocator:NULL]);
}


//
// the rect a consumer must use: the layer frame, which is where
// -renderInContext: drew the canvas
//
static struct CGBitmap   screenshot( CGContext *context, CALayer *layer)
{
   CGRect   frame;

   frame = [layer frame];
   return( [context readFramebufferBitmap:CGPixelRectMake( (NSInteger) frame.origin.x,
                                                           (NSInteger) frame.origin.y,
                                                           (NSInteger) frame.size.width,
                                                           (NSInteger) frame.size.height)
                  framebufferBitmapType:CGFramebufferRGBABytes
                              allocator:NULL]);
}


//
// a canvas that is not anchored at its own origin: drawing around 0,0 must
// still land inside the layer frame
//
static int   check_shifted_canvas( void)
{
   CGCairoBitmapContext   *context;
   OffsetLayer            *layer;
   struct CGBitmap         bitmap;

   context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( W, H)];
   if( ! context)
   {
      fprintf( stderr, "layer offset: could not create context\n");
      return( 0);
   }

   layer = [OffsetLayer layerWithFrame:CGRectMake( 0, 0, 8, 8)];
   [layer setBounds:CGRectMake( -4, -4, 8, 8)];
   [layer setCanvas:CGRectMake( -4, -4, 8, 8)];
   [layer setColor:CGColorMake( 0.0, 0.0, 1.0, 1.0)];

   [layer renderInContext:context];

   // canvas (-4,-4)...(4,4) is frame (0,0)...(8,8)
   bitmap = whole_canvas( context);
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "layer offset: no readback\n");
      return( 0);
   }
   if( ! check_pixel( bitmap, 4, 4, 0.0, 0.0, 1.0, 1.0, "shifted canvas drawn"))
   {
      CGBitmapDone( bitmap);
      return( 0);
   }
   CGBitmapDone( bitmap);
   printf( "canvas origin draw: OK\n");

   //
   // the content sits at the frame origin, so the screenshot is the same
   // pixels either way here
   //
   bitmap = screenshot( context, layer);
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "layer offset: no screenshot\n");
      return( 0);
   }
   if( bitmap.info.size.width != 8 || bitmap.info.size.height != 8)
   {
      fprintf( stderr, "layer offset: canvas screenshot is %dx%d, not 8x8\n",
               (int) bitmap.info.size.width, (int) bitmap.info.size.height);
      CGBitmapDone( bitmap);
      return( 0);
   }
   if( ! check_pixel( bitmap, 4, 4, 0.0, 0.0, 1.0, 1.0, "shifted canvas screenshot"))
   {
      CGBitmapDone( bitmap);
      return( 0);
   }
   CGBitmapDone( bitmap);
   printf( "canvas origin screenshot: OK\n");

   return( 1);
}


//
// a layer that does not sit at the framebuffer origin
//
static int   check_offset_frame( void)
{
   CGCairoBitmapContext   *context;
   OffsetLayer            *layer;
   struct CGBitmap         bitmap;
   struct CGBitmap         whole;

   context = [CGCairoBitmapContext contextWithPixelSize:CGPixelSizeMake( W, H)];
   if( ! context)
   {
      fprintf( stderr, "layer offset: could not create context\n");
      return( 0);
   }

   layer = [OffsetLayer layerWithFrame:CGRectMake( 4, 4, 8, 8)];
   [layer setColor:CGColorMake( 0.0, 1.0, 0.0, 1.0)];

   [layer renderInContext:context];

   whole = whole_canvas( context);
   if( CGBitmapIsNull( whole))
   {
      fprintf( stderr, "layer offset: no readback\n");
      return( 0);
   }
   if( ! check_pixel( whole, 8, 8, 0.0, 1.0, 0.0, 1.0, "offset drawn"))
   {
      CGBitmapDone( whole);
      return( 0);
   }
   CGBitmapDone( whole);
   printf( "offset draw: OK\n");

   //
   // the trap first: a canvas-anchored read of a layer at (4,4) starts at the
   // framebuffer corner, where nothing was drawn
   //
   bitmap = [context readFramebufferBitmap:CGPixelRectMake( 0, 0, 8, 8)
                  framebufferBitmapType:CGFramebufferRGBABytes
                              allocator:NULL];
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "layer offset: no canvas anchored read\n");
      return( 0);
   }
   if( ! check_pixel( bitmap, 1, 1, 0.0, 0.0, 0.0, 0.0, "canvas anchored read"))
   {
      CGBitmapDone( bitmap);
      return( 0);
   }
   CGBitmapDone( bitmap);
   printf( "canvas anchored read: OK\n");

   //
   // the layer's content is 8x8 at (4,4), so image pixel (1,1) is the layer's
   // own pixel (1,1), not framebuffer (1,1)
   //
   bitmap = screenshot( context, layer);
   if( CGBitmapIsNull( bitmap))
   {
      fprintf( stderr, "layer offset: no screenshot\n");
      return( 0);
   }
   if( bitmap.info.size.width != 8 || bitmap.info.size.height != 8)
   {
      fprintf( stderr, "layer offset: canvas screenshot is %dx%d, not 8x8\n",
               (int) bitmap.info.size.width, (int) bitmap.info.size.height);
      CGBitmapDone( bitmap);
      return( 0);
   }
   if( ! check_pixel( bitmap, 1, 1, 0.0, 1.0, 0.0, 1.0, "offset screenshot"))
   {
      CGBitmapDone( bitmap);
      return( 0);
   }
   CGBitmapDone( bitmap);
   printf( "offset screenshot: OK\n");

   return( 1);
}


int   main( int argc, char *argv[])
{
   (void) argc;
   (void) argv;

   if( ! check_shifted_canvas())
      return( 1);
   if( ! check_offset_frame())
      return( 1);

   return( 0);
}
