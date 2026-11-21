#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <cairo/cairo.h>
#include <math.h>
#include <stdio.h>
#include <sys/stat.h>

#ifndef M_PI
# define M_PI 3.14159265358979323846
#endif

//
// Cairo demo: a Gouraud-shaded triangle rotating one full revolution over
// 30 frames.
//
// Writes frames/triangle-00.png ... frames/triangle-29.png using the
// MulleCGCairo CGFunctionTable for transforms/path and a Cairo mesh pattern
// for per-corner color interpolation (the Cairo equivalent of OpenGL's
// per-vertex Gouraud shading). No display or GPU is required.
//

#define W       160
#define H       160
#define FRAMES  30
#define RADIUS  56.0

extern CGFunctionTable   CGCairoFunctionTable;


static void   draw_triangle( cairo_t *cr, double angle)
{
   cairo_pattern_t   *mesh;
   double            halfBase;

   // isosceles, not equilateral, so every frame has a distinct orientation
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

      // Gouraud shading: a mesh patch with one color per triangle corner.
      mesh = cairo_pattern_create_mesh();
      cairo_mesh_pattern_begin_patch( mesh);
      cairo_mesh_pattern_move_to( mesh, 0.0, -RADIUS);
      cairo_mesh_pattern_line_to( mesh, halfBase, RADIUS * 0.5);
      cairo_mesh_pattern_line_to( mesh, -halfBase, RADIUS * 0.5);
      cairo_mesh_pattern_set_corner_color_rgb( mesh, 0, 1.0, 0.0, 0.0);
      cairo_mesh_pattern_set_corner_color_rgb( mesh, 1, 0.0, 1.0, 0.0);
      cairo_mesh_pattern_set_corner_color_rgb( mesh, 2, 0.0, 0.35, 1.0);
      cairo_mesh_pattern_end_patch( mesh);

      cairo_set_source( cr, mesh);
      cairo_pattern_destroy( mesh);
      cairo_fill( cr);
   }
   CGCairoFunctionTable.restore( cr);
}


static void   fill_background( cairo_t *cr)
{
   CGCairoFunctionTable.fillColor( cr, CGColorMake( 0.08, 0.09, 0.12, 1.0));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 0, 0, W, H));
   CGCairoFunctionTable.fill( cr);
}


int   main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   cairo_status_t    status;
   char              filename[ 256];
   double            angle;
   int               i;

   (void) argc;
   (void) argv;

   mkdir( "frames", 0755);

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, W, H);
   cr      = cairo_create( surface);

   for( i = 0; i < FRAMES; i++)
   {
      angle = 2.0 * M_PI * (double) i / (double) FRAMES;

      fill_background( cr);
      draw_triangle( cr, angle);

      snprintf( filename, sizeof( filename), "frames/triangle-%02d.png", i);
      cairo_surface_flush( surface);
      status = cairo_surface_write_to_png( surface, filename);
      if( status != CAIRO_STATUS_SUCCESS)
      {
         fprintf( stderr, "rotate-triangle: could not write %s: %s\n",
                         filename, cairo_status_to_string( status));
         cairo_destroy( cr);
         cairo_surface_destroy( surface);
         return( 1);
      }
   }

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   printf( "rotate-triangle: wrote %d frames\n", FRAMES);
   return( 0);
}
