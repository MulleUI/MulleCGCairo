#import "MulleCGCairo.h"

#import "import-private.h"
#import "_MulleCGBackend.h"
#import "cairo-specific/CGContext+cairo.h"
#import <MulleCG/CGContext.h>
#import <MulleCG/CGContext+Texture.h>

#include <cairo/cairo.h>



@implementation MulleCGCairo


- (instancetype) init
{
   // Call [super init], if subclassing something else than NSObject.
   // self = [super init];

   // Release self and return nil, if object can not be inited
   //
   // if( ...)
   // {
   //    [self release];
   //    return( nil);
   // }

   //
   // Initialize ivars and properties without using the setter (preferably)
   //
   //
   //   _others = [NSMutableArray new];
   //   _value  = [@"whatever" retain];

   return( self);
}


- (void) finalize
{
   //
   // Autorelease and nil read-only properties.
   // Remove and nil yourself from relationships (like delegate, dataSource).
   // Remove yourself from NSNotificationCenter and such things.
   //
   //   [_value autorelease];
   //   _value = nil;
   [super finalize]; // call anywhere you like
}


- (void) dealloc
{
   //
   // Release instance variables, that aren't properties.
   //
   //   [_others release];
   [super dealloc];  // call at end
}


// example method
//- (id) method:(id) argument
//{
//   return( self);
//}

@end


@implementation CGContext( cairo)

- (void) _initNanoVGWithGraphicsOptions:(UIGraphicsOptions) options
{
   cairo_surface_t   *surface;
   cairo_t           *cr;

   (void) options;

   if( _cgBackend.context)
      return;

#if MULLE_CG_CAIRO_BACKEND_KIND != MULLE_CG_CAIRO_BACKEND_IMAGE_ID
# error "Selected Cairo backend is not implemented yet in MulleCGCairo"
#endif

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 1, 1);
   if( cairo_surface_status( surface) != CAIRO_STATUS_SUCCESS)
   {
      cairo_surface_destroy( surface);
      return;
   }

   cr = cairo_create( surface);
   cairo_surface_destroy( surface);
   if( cairo_status( cr) != CAIRO_STATUS_SUCCESS)
   {
      cairo_destroy( cr);
      return;
   }

   _cgBackend.context = cr;
   _cgBackend.functions = CGCairoFunctionTable;
   _cgBackend.backendFunctions = CGCairoBackendFunctionTable;
}


- (void) _finalizeNanoVG
{
   if( ! _cgBackend.context)
      return;
   cairo_destroy( (cairo_t *) _cgBackend.context);
   _cgBackend.context = NULL;
}

@end


@implementation CGContext( cairoTexture)

- (void) deleteTextureIDs
{
}


- (void) deleteGPUFramebuffers
{
}


- (void) deleteTextureID:(CGTextureID) textureID
{
   (void) textureID;
}


- (void) forgetTextureID:(CGTextureID) textureID
{
   (void) textureID;
}


- (void) deleteGPUFramebuffer:(CGGPUFramebuffer *) gpuFramebuffer
{
   (void) gpuFramebuffer;
}

@end
