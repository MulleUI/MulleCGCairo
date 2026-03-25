#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <MulleCG/CGTypes.h>
#include <MulleUIBase/UITextTypes.h>
#include <cairo/cairo.h>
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

   if( ! CGCairoFunctionTable.createFont ||
       ! CGCairoFunctionTable.findFont ||
       ! CGCairoFunctionTable.fontFaceId ||
       ! CGCairoFunctionTable.getFontHandle)
   {
      printf( "fontRegistry: NOT IMPLEMENTED\n");
      return( 1);
   }

   sans_id = CGCairoFunctionTable.createFont( cr, "Sans", "unused");
   serif_id = CGCairoFunctionTable.createFontMem( cr, "Serif", text, sizeof( text), 0);
   found_id = CGCairoFunctionTable.findFont( cr, "Sans");
   CGCairoFunctionTable.fontFaceId( cr, sans_id);
   handle = CGCairoFunctionTable.getFontHandle( cr, sans_id);

   if( sans_id == CGFontIDInvalid || serif_id == CGFontIDInvalid || found_id != sans_id || ! handle)
   {
      printf( "fontRegistry: FAILED\n");
      return( 1);
   }
   printf( "fontRegistry: OK\n");

   if( ! CGCairoFunctionTable.textBox || ! CGCairoFunctionTable.textBoxBounds)
   {
      printf( "textBox: NOT IMPLEMENTED\n");
      return( 1);
   }

   CGCairoFunctionTable.fontSize( cr, 14.0);
   CGCairoFunctionTable.textLineHeight( cr, 1.2);
   CGCairoFunctionTable.textColor( cr, CGColorMake( 1.0, 1.0, 1.0, 1.0));
   CGCairoFunctionTable.textBox( cr, CGPointMake( 10.0, 30.0), 55.0, text, (size_t) -1);
   CGCairoFunctionTable.textBoxBounds( cr,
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
   printf( "Advanced text operations work!\n");
   return( 0);
}
