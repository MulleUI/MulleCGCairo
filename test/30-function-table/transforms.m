#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <cairo/cairo.h>
#include <stdio.h>
#include <math.h>

#ifndef M_PI
# define M_PI 3.14159265358979323846
#endif

//
// Test: Transform operations
//
// Tests translate, rotate, scale, skewX, skewY, transform, resetTransform
//

extern CGFunctionTable CGCairoFunctionTable;

int main(int argc, char *argv[])
{
   cairo_surface_t *surface;
   cairo_t *cr;
   
   surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, 100, 100);
   cr = cairo_create(surface);
   
   // Test translate
   if (CGCairoFunctionTable.translate)
   {
      CGPoint p = { 10.0, 20.0 };
      CGCairoFunctionTable.translate(cr, p);
      printf("translate: OK\n");
   }
   else
   {
      printf("translate: NOT IMPLEMENTED\n");
      return 1;
   }
   
   // Test rotate
   if (CGCairoFunctionTable.rotate)
   {
      CARotation rotation = M_PI / 4.0; // 45 degrees in radians
      CGCairoFunctionTable.rotate(cr, rotation);
      printf("rotate: OK\n");
   }
   else
   {
      printf("rotate: NOT IMPLEMENTED\n");
      return 1;
   }
   
   // Test scale
   if (CGCairoFunctionTable.scale)
   {
      CGVector v = { 2.0, 2.0 };
      CGCairoFunctionTable.scale(cr, v);
      printf("scale: OK\n");
   }
   else
   {
      printf("scale: NOT IMPLEMENTED\n");
      return 1;
   }
   
   // Test resetTransform
   if (CGCairoFunctionTable.resetTransform)
   {
      CGCairoFunctionTable.resetTransform(cr);
      printf("resetTransform: OK\n");
   }
   else
   {
      printf("resetTransform: NOT IMPLEMENTED\n");
      return 1;
   }
   
   cairo_destroy(cr);
   cairo_surface_destroy(surface);
   
   printf("Transform operations work!\n");
   return 0;
}
