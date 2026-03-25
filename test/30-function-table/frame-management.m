#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <cairo/cairo.h>
#include <stdio.h>

//
// Test: Cairo function table basic functions
//
// Tests that our CGCairoFunctionTable exists and basic functions work.
// We test with a simple Cairo surface directly (not through CGContext yet).
//

extern CGFunctionTable CGCairoFunctionTable;

int main(int argc, char *argv[])
{
   cairo_surface_t *surface;
   cairo_t *cr;
   CGSize size = { 100, 100 };
   
   // Create a simple Cairo surface and context
   surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, 100, 100);
   cr = cairo_create(surface);
   
   // Test beginFrame function exists and doesn't crash
   if (CGCairoFunctionTable.beginFrame)
   {
      CGCairoFunctionTable.beginFrame(cr, size, 1.0);
      printf("beginFrame: OK\n");
   }
   else
   {
      printf("beginFrame: NOT IMPLEMENTED\n");
      return 1;
   }
   
   // Test endFrame
   if (CGCairoFunctionTable.endFrame)
   {
      CGCairoFunctionTable.endFrame(cr);
      printf("endFrame: OK\n");
   }
   else
   {
      printf("endFrame: NOT IMPLEMENTED\n");
      return 1;
   }
   
   // Cleanup
   cairo_destroy(cr);
   cairo_surface_destroy(surface);
   
   printf("Frame management functions work!\n");
   return 0;
}
