#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGTypes.h>
#include <MulleUIBase/UITextTypes.h>
#include <cairo/cairo.h>
#include <fontconfig/fontconfig.h>
#include <stdio.h>

extern CGFunctionTable   CGCairoFunctionTable;

int main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   struct UITextRow  rows[ 8];
   char              text1[] = "alpha-beta/gamma delta";
   char              text2[] = "one\r\ntwo\rthree\nfour";
   char              text3[] = "aa" "\xE3\x80\x80" "bb" "\xE2\x80\x94" "cc" "\xE2\x80\xA8" "dd";
   NSUInteger        n1;
   NSUInteger        n2;
   NSUInteger        n3;
   unsigned int      i;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 280, 140);
   cr = cairo_create( surface);

   if( ! CGCairoFontFunctionTable.textBreakLines || ! CGCairoFontFunctionTable.clearType)
   {
      printf( "textParity: NOT IMPLEMENTED\n");
      return( 1);
   }

   CGCairoFontFunctionTable.fontSize( cr, 14.0);
   CGCairoFontFunctionTable.clearType( cr, 0);
   n1 = CGCairoFontFunctionTable.textBreakLines( cr,
                                             text1,
                                             (size_t) -1,
                                             55.0,
                                             rows,
                                             8,
                                             sizeof( struct UITextRow));
   if( n1 == 0 || n1 > 8)
   {
      printf( "textBreakWrap: FAILED\n");
      return( 1);
   }
   printf( "textBreakWrap: count=%u\n", (unsigned int) n1);
   for( i = 0; i < n1; ++i)
      printf( "wrap%u: loc=%u len=%u\n",
              i,
              (unsigned int) rows[ i].range.location,
              (unsigned int) rows[ i].range.length);

   CGCairoFontFunctionTable.clearType( cr, 1);
   n2 = CGCairoFontFunctionTable.textBreakLines( cr,
                                             text2,
                                             (size_t) -1,
                                             200.0,
                                             rows,
                                             8,
                                             sizeof( struct UITextRow));
   if( n2 < 4 || n2 > 8)
   {
      printf( "textBreakCRLF: FAILED\n");
      return( 1);
   }
   printf( "textBreakCRLF: count=%u\n", (unsigned int) n2);
   for( i = 0; i < n2; ++i)
      printf( "crlf%u: loc=%u len=%u\n",
              i,
              (unsigned int) rows[ i].range.location,
              (unsigned int) rows[ i].range.length);

   n3 = CGCairoFontFunctionTable.textBreakLines( cr,
                                             text3,
                                             (size_t) -1,
                                             55.0,
                                             rows,
                                             8,
                                             sizeof( struct UITextRow));
   if( n3 < 2 || n3 > 8)
   {
      printf( "textBreakUTF8: FAILED\n");
      return( 1);
   }
   printf( "textBreakUTF8: count=%u\n", (unsigned int) n3);
   for( i = 0; i < n3; ++i)
      printf( "utf8%u: loc=%u len=%u\n",
              i,
              (unsigned int) rows[ i].range.location,
              (unsigned int) rows[ i].range.length);

   printf( "clearType: toggled\n");
   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   /* cairo's toy font API and fontconfig behind it keep process-wide caches.
      Release them so a leak check only reports memory owned by this test. */
   cairo_debug_reset_static_data();
   FcFini();
   printf( "Text parity operations work!\n");
   return( 0);
}
