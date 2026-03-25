#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGTypes.h>
#include <cairo/cairo.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <unistd.h>

extern CGFunctionTable   CGCairoFunctionTable;

static const unsigned char   tiny_png[] =
{
   0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
   0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
   0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
   0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
   0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
   0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
   0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
   0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
   0x42, 0x60, 0x82
};

static int   _surface_has_content( cairo_surface_t *surface)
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
   unsigned char     rgba[ 4 * 4 * 4];
   unsigned char     update[ 4 * 4 * 4];
   CGTextureID       rgbaID;
   CGTextureID       memID;
   CGTextureID       fileID;
   CGPixelSize       size;
   FILE              *fp;
   char              filename[ 256];
   int               i;

   (void) argc;
   (void) argv;

   memset( rgba, 0, sizeof( rgba));
   memset( update, 0, sizeof( update));
   for( i = 0; i < 16; ++i)
   {
      rgba[ i * 4 + 0] = 255;
      rgba[ i * 4 + 1] = (unsigned char) (i * 8);
      rgba[ i * 4 + 2] = 0;
      rgba[ i * 4 + 3] = 255;

      update[ i * 4 + 0] = 0;
      update[ i * 4 + 1] = 0;
      update[ i * 4 + 2] = 255;
      update[ i * 4 + 3] = 255;
   }

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 64, 64);
   cr = cairo_create( surface);

   if( ! CGCairoFunctionTable.createImageRGBA ||
       ! CGCairoFunctionTable.updateImage ||
       ! CGCairoFunctionTable.imageSize ||
       ! CGCairoFunctionTable.deleteImage)
   {
      printf( "image-api: NOT IMPLEMENTED\n");
      return( 1);
   }

   rgbaID = CGCairoFunctionTable.createImageRGBA( cr, 4, 4, 0, rgba);
   if( rgbaID == CGTextureIDInvalid)
   {
      printf( "createImageRGBA: FAILED\n");
      return( 1);
   }

   size = CGCairoFunctionTable.imageSize( cr, rgbaID);
   if( size.width != 4 || size.height != 4)
   {
      printf( "imageSize: FAILED\n");
      return( 1);
   }
   printf( "createImageRGBA/imageSize: OK\n");

   CGCairoFunctionTable.updateImage( cr, rgbaID, update);
   printf( "updateImage: OK\n");

   if( ! CGCairoFunctionTable.setFillImagePattern ||
       ! CGCairoFunctionTable.fill ||
       ! CGCairoFunctionTable.rect)
   {
      printf( "imagePattern: NOT IMPLEMENTED\n");
      return( 1);
   }

   CGCairoFunctionTable.setFillImagePattern( cr,
                                             rgbaID,
                                             CGRectMake( 0.0, 0.0, 16.0, 16.0),
                                             0.0,
                                             1.0);
   CGCairoFunctionTable.rect( cr, CGRectMake( 8.0, 8.0, 48.0, 48.0));
   CGCairoFunctionTable.fill( cr);
   if( ! _surface_has_content( surface))
   {
      printf( "imagePattern: FAILED\n");
      return( 1);
   }
   printf( "imagePattern: OK\n");

   if( ! CGCairoFunctionTable.createImageMem || ! CGCairoFunctionTable.createImage)
   {
      printf( "createImageMem/createImage: NOT IMPLEMENTED\n");
      return( 1);
   }

   memID = CGCairoFunctionTable.createImageMem( cr,
                                                0,
                                                (void *) tiny_png,
                                                sizeof( tiny_png));
   if( memID == CGTextureIDInvalid)
   {
      printf( "createImageMem: FAILED\n");
      return( 1);
   }
   printf( "createImageMem: OK\n");

   snprintf( filename, sizeof( filename), "/tmp/mullecgcairo-image-ops-%ld.png", (long) getpid());
   fp = fopen( filename, "wb");
   if( ! fp)
   {
      printf( "createImage: TEST_SETUP_FAILED\n");
      return( 1);
   }
   if( fwrite( tiny_png, 1, sizeof( tiny_png), fp) != sizeof( tiny_png))
   {
      fclose( fp);
      unlink( filename);
      printf( "createImage: TEST_SETUP_FAILED\n");
      return( 1);
   }
   fclose( fp);

   fileID = CGCairoFunctionTable.createImage( cr, filename, 0);
   unlink( filename);
   if( fileID == CGTextureIDInvalid)
   {
      printf( "createImage: FAILED\n");
      return( 1);
   }
   printf( "createImage: OK\n");

   CGCairoFunctionTable.deleteImage( cr, rgbaID);
   CGCairoFunctionTable.deleteImage( cr, memID);
   CGCairoFunctionTable.deleteImage( cr, fileID);
   printf( "deleteImage: OK\n");

   cairo_destroy( cr);
   cairo_surface_destroy( surface);
   printf( "Image operations work!\n");
   return( 0);
}
