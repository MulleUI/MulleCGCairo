//
// CGContext+cairo.h
// MulleCGCairo
//
// Cairo backend integration for CGContext
//

#ifndef CGContext_cairo_h__
#define CGContext_cairo_h__

#import "import.h"
#include <MulleCG/include.h>

// Forward declare cairo_t so we don't pull in cairo.h publicly
typedef struct _cairo cairo_t;
typedef struct _cairo_surface cairo_surface_t;

// Cairo backend vtable instances
extern CGFunctionTable CGCairoFunctionTable;
extern CGBackendFunctionTable CGCairoBackendFunctionTable;

#endif /* CGContext_cairo_h__ */
