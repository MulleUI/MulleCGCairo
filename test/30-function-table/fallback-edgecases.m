#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGTypes.h>
#include <cairo/cairo.h>
#include <stdio.h>

extern CGFunctionTable   CGCairoFunctionTable;

int main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   CGFontID          sans_id;
   CGFontID          serif_id;
   CGFontID          invalid;
   CGFontID          rc;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 200, 100);
   cr = cairo_create( surface);

   sans_id = CGCairoFontFunctionTable.createFont( cr, "Sans", "unused");
   serif_id = CGCairoFontFunctionTable.createFont( cr, "Serif", "unused");
   invalid = CGFontIDInvalid;
   if( sans_id == invalid || serif_id == invalid)
   {
      printf( "fontSetup: FAILED\n");
      return( 1);
   }

   rc = CGCairoFontFunctionTable.addFallbackFontId( cr, invalid, serif_id);
   printf( "fallback invalid base: %s\n", rc == invalid ? "OK" : "FAIL");

   rc = CGCairoFontFunctionTable.addFallbackFontId( cr, sans_id, invalid);
   printf( "fallback invalid child: %s\n", rc == invalid ? "OK" : "FAIL");

   rc = CGCairoFontFunctionTable.addFallbackFontId( cr, sans_id, sans_id);
   printf( "fallback self: %s\n", rc == sans_id ? "OK" : "FAIL");

   rc = CGCairoFontFunctionTable.addFallbackFont( cr, "Sans", "Serif");
   printf( "fallback by name: %s\n", rc == sans_id ? "OK" : "FAIL");

   rc = CGCairoFontFunctionTable.addFallbackFont( cr, "Sans", "MissingFont");
   printf( "fallback missing name: %s\n", rc == invalid ? "OK" : "FAIL");

   CGCairoFontFunctionTable.resetFallbackFontsId( cr, invalid);
   CGCairoFontFunctionTable.resetFallbackFonts( cr, NULL);
   printf( "fallback reset all: OK\n");

   cairo_destroy( cr);
   cairo_surface_destroy( surface);
   printf( "Fallback edge cases work!\n");
   return( 0);
}
