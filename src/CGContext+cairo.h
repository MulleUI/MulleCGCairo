//
// CGContext+cairo.h
// MulleCGCairo
//
// Cairo backend integration for CGContext
//
#import "import.h"


// Forward declare cairo_t so we don't pull in cairo.h publicly
typedef struct _cairo            cairo_t;
typedef struct _cairo_surface    cairo_surface_t;

@interface CGContext( cairo)
@end

@interface CGContext( cairoTexture)
@end
