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
   CGTextureID       id;
   CGPixelSize       size;
   unsigned char     rgba[ 4 * 4 * 4];

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 64, 64);
   cr = cairo_create( surface);

   id = CGCairoFunctionTable.createImage( cr, NULL, 0);
   printf( "createImage null: %s\n", id == CGTextureIDInvalid ? "OK" : "FAIL");

   id = CGCairoFunctionTable.createImage( cr, "", 0);
   printf( "createImage empty: %s\n", id == CGTextureIDInvalid ? "OK" : "FAIL");

   id = CGCairoFunctionTable.createImageMem( cr, 0, NULL, 0);
   printf( "createImageMem null: %s\n", id == CGTextureIDInvalid ? "OK" : "FAIL");

   id = CGCairoFunctionTable.createImageRGBA( cr, 0, 0, 0, rgba);
   printf( "createImageRGBA zero-size: %s\n", id == CGTextureIDInvalid ? "OK" : "FAIL");

   size = CGCairoFunctionTable.imageSize( cr, CGTextureIDInvalid);
   printf( "imageSize invalid: %s\n", (size.width == 0 && size.height == 0) ? "OK" : "FAIL");

   CGCairoFunctionTable.updateImage( cr, CGTextureIDInvalid, rgba);
   CGCairoFunctionTable.deleteImage( cr, CGTextureIDInvalid);
   printf( "update/delete invalid: OK\n");

   cairo_destroy( cr);
   cairo_surface_destroy( surface);
   printf( "Image edge cases work!\n");
   return( 0);
}
