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
   CGFontID          sans_id;
   CGFontID          serif_id;
   CGFontID          found_id;
   CGRect            box;
   char              text[] = "one two three four";
   void              *handle;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 240, 140);
   cr = cairo_create( surface);

   if( ! CGCairoFontFunctionTable.createFont ||
       ! CGCairoFontFunctionTable.findFont ||
       ! CGCairoFontFunctionTable.fontFaceId ||
       ! CGCairoFontFunctionTable.getFontHandle)
   {
      printf( "fontRegistry: NOT IMPLEMENTED\n");
      return( 1);
   }

   sans_id = CGCairoFontFunctionTable.createFont( cr, "Sans", "unused");
   serif_id = CGCairoFontFunctionTable.createFontMem( cr, "Serif", text, sizeof( text), 0);
   found_id = CGCairoFontFunctionTable.findFont( cr, "Sans");
   CGCairoFontFunctionTable.fontFaceId( cr, sans_id);
   handle = CGCairoFontFunctionTable.getFontHandle( cr, sans_id);

   if( sans_id == CGFontIDInvalid || serif_id == CGFontIDInvalid || found_id != sans_id || ! handle)
   {
      printf( "fontRegistry: FAILED\n");
      return( 1);
   }
   printf( "fontRegistry: OK\n");

   if( ! CGCairoFontFunctionTable.textBox || ! CGCairoFontFunctionTable.textBoxBounds)
   {
      printf( "textBox: NOT IMPLEMENTED\n");
      return( 1);
   }

   CGCairoFontFunctionTable.fontSize( cr, 14.0);
   CGCairoFontFunctionTable.textLineHeight( cr, 1.2);
   CGCairoFontFunctionTable.textColor( cr, CGColorMake( 1.0, 1.0, 1.0, 1.0));
   CGCairoFontFunctionTable.textBox( cr, CGPointMake( 10.0, 30.0), 55.0, text, (size_t) -1);
   CGCairoFontFunctionTable.textBoxBounds( cr,
                                       CGPointMake( 10.0, 30.0),
                                       text,
                                       (size_t) -1,
                                       55.0,
                                       &box);
   if( CGRectIsNull( box) || box.size.width <= 0.0 || box.size.height <= 0.0)
   {
      printf( "textBox: FAILED\n");
      return( 1);
   }
   printf( "textBox: OK\n");

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   /* cairo's toy font API and fontconfig behind it keep process-wide caches.
      Release them so a leak check only reports memory owned by this test. */
   cairo_debug_reset_static_data();
   FcFini();
   printf( "Advanced text operations work!\n");
   return( 0);
}
