//
// Cairo demo: render the rotating Gouraud triangle into a CGBitmap-backed
// Cairo target, then write PNGs through CGBitmapWriteToPNGFile.
//
// This is the headless seam we want: Cairo owns the pixels, CGBitmap describes
// them as native ARGB32/premultiplied BGRA, and the PNG writer converts that
// back to canonical straight RGBA. No window, GL context, or UIPureWindow is
// involved.
//
#import "import-private.h"
#import "CGCairoTarget.h"

#include <MulleCG/CGFunctionTable.h>
#include <cairo/cairo.h>
#include <math.h>
#include <stdio.h>
#include <sys/stat.h>

#ifndef M_PI
# define M_PI 3.14159265358979323846
#endif

#define W       160
#define H       160
#define FRAMES  30
#define RADIUS  56.0

extern CGFunctionTable   CGCairoFunctionTable;


static void   fill_background( cairo_t *cr)
{
   CGCairoFunctionTable.fillColor( cr, CGColorMake( 0.08, 0.09, 0.12, 1.0));
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.rect( cr, CGRectMake( 0, 0, W, H));
   CGCairoFunctionTable.fill( cr);
}


static void   draw_triangle( cairo_t *cr, double angle)
{
   cairo_pattern_t   *mesh;
   double            halfBase;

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


int   main( int argc, char *argv[])
{
   struct CGCairoTarget   target;
   cairo_t                *cr;
   char                   filename[ 256];
   float                  rgba[ 4];
   double                 angle;
   int                    i;

   (void) argc;
   (void) argv;

   mkdir( "frames", 0755);

   if( CGCairoTargetInit( &target, CGPixelSizeMake( W, H), NULL))
   {
      fprintf( stderr, "cairo-bitmap: could not create CGBitmap target\n");
      return( 1);
   }

   cr = CGCairoTargetGetCairoContext( &target);
   for( i = 0; i < FRAMES; i++)
   {
      angle = 2.0 * M_PI * (double) i / (double) FRAMES;

      fill_background( cr);
      draw_triangle( cr, angle);

      snprintf( filename, sizeof( filename), "frames/cairo-bitmap-%02d.png", i);
      if( CGCairoTargetWritePNGFile( &target, filename))
      {
         fprintf( stderr, "cairo-bitmap: could not write %s\n", filename);
         CGCairoTargetDone( &target);
         return( 1);
      }
   }

   CGBitmapColorAverage1x1AtPoint( CGCairoTargetGetBitmap( &target),
                                   W / 2,
                                   H / 2,
                                   rgba);
   if( rgba[ 3] < 0.5f)
   {
      fprintf( stderr, "cairo-bitmap: target center is unexpectedly transparent\n");
      CGCairoTargetDone( &target);
      return( 1);
   }

   CGCairoTargetDone( &target);

   printf( "cairo-bitmap: wrote %d frames\n", FRAMES);
   return( 0);
}
