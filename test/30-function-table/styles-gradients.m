#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGTypes.h>
#include <cairo/cairo.h>
#include <stdio.h>

extern CGFunctionTable   CGCairoFunctionTable;

static int   _has_rgba_content( cairo_surface_t *surface)
{
   unsigned char   *data;
   int             stride;
   int             x;
   int             y;

   cairo_surface_flush( surface);
   data = cairo_image_surface_get_data( surface);
   stride = cairo_image_surface_get_stride( surface);

   for( y = 0; y < cairo_image_surface_get_height( surface); ++y)
   {
      unsigned char   *row;

      row = &data[ y * stride];
      for( x = 0; x < cairo_image_surface_get_width( surface); ++x)
      {
         unsigned char   *px;

         px = &row[ x * 4];
         if( px[ 0] || px[ 1] || px[ 2] || px[ 3])
            return( 1);
      }
   }
   return( 0);
}

int main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   CGRect            rect;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 128, 128);
   cr = cairo_create( surface);
   rect = CGRectMake( 8.0, 8.0, 112.0, 112.0);

   if( ! CGCairoFunctionTable.scissor ||
       ! CGCairoFunctionTable.intersectScissor ||
       ! CGCairoFunctionTable.resetScissor)
   {
      printf( "scissor: NOT IMPLEMENTED\n");
      return( 1);
   }

   CGCairoFunctionTable.scissor( cr, rect);
   CGCairoFunctionTable.intersectScissor( cr, CGRectMake( 16.0, 16.0, 80.0, 80.0));
   CGCairoFunctionTable.resetScissor( cr);
   printf( "scissor: OK\n");

   if( ! CGCairoFunctionTable.globalCompositeOperation ||
       ! CGCairoFunctionTable.globalCompositeBlendFunc ||
       ! CGCairoFunctionTable.globalCompositeBlendFuncSeparate)
   {
      printf( "composite: NOT IMPLEMENTED\n");
      return( 1);
   }

   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationSourceOver);
   CGCairoFunctionTable.globalCompositeBlendFunc( cr,
                                                  CGBlendFactorOne,
                                                  CGBlendFactorOneMinusSrcAlpha);
   CGCairoFunctionTable.globalCompositeBlendFuncSeparate( cr,
                                                          CGBlendFactorOne,
                                                          CGBlendFactorOneMinusSrcAlpha,
                                                          CGBlendFactorOne,
                                                          CGBlendFactorOneMinusSrcAlpha);
   printf( "composite: OK\n");

   if( ! CGCairoFunctionTable.setFillLinearGradient ||
       ! CGCairoFunctionTable.setStrokeRadialGradient ||
       ! CGCairoFunctionTable.fill ||
       ! CGCairoFunctionTable.stroke ||
       ! CGCairoFunctionTable.rect ||
       ! CGCairoFunctionTable.strokeWidth)
   {
      printf( "gradients: NOT IMPLEMENTED\n");
      return( 1);
   }

   CGCairoFunctionTable.globalAlpha( cr, 1.0);
   CGCairoFunctionTable.setFillLinearGradient( cr,
                                               CGPointMake( 0.0, 0.0),
                                               CGPointMake( 128.0, 128.0),
                                               CGColorMake( 1.0, 0.0, 0.0, 1.0),
                                               CGColorMake( 0.0, 0.0, 1.0, 1.0));
   CGCairoFunctionTable.rect( cr, CGRectMake( 4.0, 4.0, 120.0, 120.0));
   CGCairoFunctionTable.fill( cr);

   CGCairoFunctionTable.setStrokeRadialGradient( cr,
                                                 CACircleMake( 64.0, 64.0, 56.0),
                                                 CGColorMake( 0.0, 1.0, 0.0, 1.0),
                                                 8.0,
                                                 CGColorMake( 0.0, 0.0, 0.0, 0.2));
   CGCairoFunctionTable.strokeWidth( cr, 5.0);
   CGCairoFunctionTable.rect( cr, CGRectMake( 12.0, 12.0, 104.0, 104.0));
   CGCairoFunctionTable.stroke( cr);

   if( ! _has_rgba_content( surface))
   {
      printf( "gradients: FAILED\n");
      return( 1);
   }
   printf( "gradients: OK\n");

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   printf( "Style and gradient operations work!\n");
   return( 0);
}
