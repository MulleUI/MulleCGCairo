#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGBackendFunctionTable.h>
#include <cairo/cairo.h>
#include <math.h>
#include <stdio.h>
#include <sys/stat.h>

#ifndef M_PI
# define M_PI 3.14159265358979323846
#endif

//
// Cairo demo: four-color Gouraud texture mapped onto a rotating triangle.
//
// A small 4x4 CGFramebuffer is filled with four corner colors and registered
// as an image texture. The triangle is then filled with that texture as an
// image pattern (bilinear filtering), the classic nanovg/OpenGL "Gouraud
// bitmap" trick. Writes frames/texture-00.png ... frames/texture-29.png.
//
// No display or GPU is required.
//

#define W       160
#define H       160
#define FRAMES  30
#define RADIUS  56.0
#define TEX     4

extern CGFunctionTable          CGCairoFunctionTable;
extern CGBackendFunctionTable   CGCairoBackendFunctionTable;


static void   fill_rect( cairo_t *cr,
                         CGRect rect,
                         CGColor color)
{
   CGCairoFunctionTable.fillColor( cr, color);
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, rect);
   CGCairoFunctionTable.fill( cr);
}


static void   draw_triangle( cairo_t *cr, double angle, int texture_id)
{
   double   halfBase;

   halfBase = RADIUS * 0.75;

   CGCairoFunctionTable.save( cr);
   {
      CGCairoFunctionTable.translate( cr, CGPointMake( W / 2.0, H / 2.0));
      CGCairoFunctionTable.rotate( cr, angle);

      CGCairoFunctionTable.beginPath( cr);
      {
         CGCairoFunctionTable.moveTo( cr, CGPointMake( 0.0, -RADIUS));
         CGCairoFunctionTable.lineTo( cr, CGPointMake( halfBase, RADIUS * 0.5));
         CGCairoFunctionTable.lineTo( cr, CGPointMake( -halfBase, RADIUS * 0.5));
         CGCairoFunctionTable.closePath( cr);
      }

      CGCairoFunctionTable.setFillImagePattern( cr,
                                                texture_id,
                                                CGRectMake( -halfBase,
                                                            -RADIUS,
                                                            2.0 * halfBase,
                                                            1.5 * RADIUS),
                                                0.0,
                                                1.0);
      CGCairoFunctionTable.fill( cr);
   }
   CGCairoFunctionTable.restore( cr);
}


int   main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   void              *framebuffer;
   cairo_status_t    status;
   char              filename[ 256];
   double            angle;
   int               i;
   int               texture_id;

   (void) argc;
   (void) argv;

   mkdir( "frames", 0755);

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, W, H);
   cr      = cairo_create( surface);

   framebuffer = CGCairoBackendFunctionTable.createFramebuffer( cr, TEX, TEX, 0);
   if( ! framebuffer)
   {
      fprintf( stderr, "texture-triangle: could not create framebuffer\n");
      cairo_destroy( cr);
      cairo_surface_destroy( surface);
      return( 1);
   }

   // four corner colors: TL red, TR green, BL blue, BR yellow
   CGCairoBackendFunctionTable.bindFramebuffer( cr, framebuffer);
   {
      fill_rect( cr, CGRectMake( 0, 0, 2, 2), CGColorMake( 1.0, 0.0, 0.0, 1.0));
      fill_rect( cr, CGRectMake( 2, 0, 2, 2), CGColorMake( 0.0, 1.0, 0.0, 1.0));
      fill_rect( cr, CGRectMake( 0, 2, 2, 2), CGColorMake( 0.0, 0.0, 1.0, 1.0));
      fill_rect( cr, CGRectMake( 2, 2, 2, 2), CGColorMake( 1.0, 1.0, 0.0, 1.0));
   }
   CGCairoBackendFunctionTable.bindDrawFramebuffer( cr, NULL);
   CGCairoBackendFunctionTable.bindFramebuffer( cr, NULL);

   texture_id = CGCairoBackendFunctionTable.framebufferTextureID( cr, framebuffer);
   if( texture_id <= 0)
   {
      fprintf( stderr, "texture-triangle: framebuffer has no texture ID\n");
      CGCairoBackendFunctionTable.deleteFramebuffer( cr, framebuffer);
      cairo_destroy( cr);
      cairo_surface_destroy( surface);
      return( 1);
   }

   for( i = 0; i < FRAMES; i++)
   {
      angle = 2.0 * M_PI * (double) i / (double) FRAMES;

      fill_rect( cr,
                 CGRectMake( 0, 0, W, H),
                 CGColorMake( 0.08, 0.09, 0.12, 1.0));
      draw_triangle( cr, angle, texture_id);

      snprintf( filename, sizeof( filename), "frames/texture-%02d.png", i);
      cairo_surface_flush( surface);
      status = cairo_surface_write_to_png( surface, filename);
      if( status != CAIRO_STATUS_SUCCESS)
      {
         fprintf( stderr, "texture-triangle: could not write %s: %s\n",
                         filename, cairo_status_to_string( status));
         CGCairoBackendFunctionTable.deleteFramebuffer( cr, framebuffer);
         cairo_destroy( cr);
         cairo_surface_destroy( surface);
         return( 1);
      }
   }

   CGCairoBackendFunctionTable.deleteFramebuffer( cr, framebuffer);
   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   printf( "texture-triangle: wrote %d frames\n", FRAMES);
   return( 0);
}
