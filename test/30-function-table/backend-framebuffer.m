#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGBackendFunctionTable.h>
#include <cairo/cairo.h>
#include <stdint.h>
#include <stdio.h>

extern CGFunctionTable         CGCairoFunctionTable;
extern CGBackendFunctionTable  CGCairoBackendFunctionTable;


static uint32_t   _pixel_at( cairo_surface_t *surface, int x, int y)
{
   unsigned char   *data;
   int             stride;

   data = cairo_image_surface_get_data( surface);
   stride = cairo_image_surface_get_stride( surface);
   return( *(uint32_t *) (data + y * stride + x * 4));
}


int   main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   void              *fb;
   int               texture_id;
   uint32_t          root_before;
   uint32_t          root_after_fb_draw;
   uint32_t          root_after_default_draw;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 64, 64);
   cr = cairo_create( surface);

   if( ! CGCairoBackendFunctionTable.createFramebuffer ||
       ! CGCairoBackendFunctionTable.bindFramebuffer ||
       ! CGCairoBackendFunctionTable.deleteFramebuffer ||
       ! CGCairoBackendFunctionTable.framebufferTextureID)
   {
      printf( "backendFramebuffer: NOT IMPLEMENTED\n");
      return( 1);
   }

   root_before = _pixel_at( surface, 20, 20);

   fb = CGCairoBackendFunctionTable.createFramebuffer( cr, 32, 32, 0);
   if( ! fb)
   {
      printf( "createFramebuffer: FAILED\n");
      return( 1);
   }
   printf( "createFramebuffer: OK\n");

   texture_id = CGCairoBackendFunctionTable.framebufferTextureID( cr, fb);
   printf( "framebufferTextureID: %d\n", texture_id);

   CGCairoBackendFunctionTable.bindFramebuffer( cr, fb);
   CGCairoFunctionTable.fillColor( cr, CGColorMake( 1.0, 1.0, 1.0, 1.0));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 0, 0, 32, 32));
   CGCairoFunctionTable.fill( cr);
   CGCairoBackendFunctionTable.bindDrawFramebuffer( cr, NULL);
   CGCairoBackendFunctionTable.bindFramebuffer( cr, NULL);

   cairo_surface_flush( surface);
   root_after_fb_draw = _pixel_at( surface, 20, 20);
   if( root_after_fb_draw != root_before)
   {
      printf( "bindFramebuffer: FAILED\n");
      return( 1);
   }
   printf( "bindFramebuffer: OK\n");

   CGCairoFunctionTable.fillColor( cr, CGColorMake( 1.0, 0.0, 0.0, 1.0));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 0, 0, 4, 4));
   CGCairoFunctionTable.fill( cr);
   cairo_surface_flush( surface);

   root_after_default_draw = _pixel_at( surface, 1, 1);
   if( root_after_default_draw == 0)
   {
      printf( "defaultFramebuffer: FAILED\n");
      return( 1);
   }
   printf( "defaultFramebuffer: OK\n");

   CGCairoBackendFunctionTable.deleteFramebuffer( cr, fb);
   printf( "deleteFramebuffer: OK\n");

   cairo_destroy( cr);
   cairo_surface_destroy( surface);
   printf( "CPU backend framebuffer operations work!\n");
   return( 0);
}
