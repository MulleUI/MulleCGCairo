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
   cairo_surface_t            *surface;
   cairo_t                    *cr;
   struct UIGlyphPosition     glyphs[ 64];
   struct UITextRow           rows[ 8];
   char                       text[] = "abc def ghi";
   NSUInteger                 n_glyphs;
   NSUInteger                 n_rows;
   unsigned int               i;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 200, 120);
   cr = cairo_create( surface);

   if( ! CGCairoFontFunctionTable.textGlyphPositions ||
       ! CGCairoFontFunctionTable.textBreakLines ||
       ! CGCairoFontFunctionTable.fontSize)
   {
      printf( "textLayout: NOT IMPLEMENTED\n");
      return( 1);
   }

   CGCairoFontFunctionTable.fontSize( cr, 14.0);
   n_glyphs = CGCairoFontFunctionTable.textGlyphPositions( cr,
                                                       CGPointMake( 10.0, 30.0),
                                                       text,
                                                       (size_t) -1,
                                                       glyphs,
                                                       64);
   if( n_glyphs == 0)
   {
      printf( "glyphPositions: FAILED\n");
      return( 1);
   }
   printf( "glyphPositions: count=%u\n", (unsigned int) n_glyphs);

   for( i = 0; i + 1 < n_glyphs; ++i)
   {
      if( glyphs[ i + 1].x < glyphs[ i].x)
      {
         printf( "glyphPositions: ORDER_FAILED\n");
         return( 1);
      }
   }
   printf( "glyphPositions: monotonic=OK\n");

   n_rows = CGCairoFontFunctionTable.textBreakLines( cr,
                                                 text,
                                                 (size_t) -1,
                                                 36.0,
                                                 rows,
                                                 8,
                                                 sizeof( struct UITextRow));
   if( n_rows == 0 || n_rows > 8)
   {
      printf( "textBreakLines: FAILED\n");
      return( 1);
   }

   printf( "textBreakLines: count=%u\n", (unsigned int) n_rows);
   for( i = 0; i < n_rows; ++i)
      printf( "row%u: loc=%u len=%u\n",
              i,
              (unsigned int) rows[ i].range.location,
              (unsigned int) rows[ i].range.length);

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   /* cairo's toy font API and fontconfig behind it keep process-wide caches.
      Release them so a leak check only reports memory owned by this test. */
   cairo_debug_reset_static_data();
   FcFini();
   printf( "Text layout operations work!\n");
   return( 0);
}
