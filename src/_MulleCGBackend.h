#ifndef _mulle_cg_cairo_backend_h__
#define _mulle_cg_cairo_backend_h__

// MEMO: keep this header standalone (no other includes).
// Exactly one backend should be active. Default is CPU image backend.

#if !defined( MULLE_CG_CAIRO_BACKEND_IMAGE) && \
    !defined( MULLE_CG_CAIRO_BACKEND_XLIB)  && \
    !defined( MULLE_CG_CAIRO_BACKEND_QUARTZ) && \
    !defined( MULLE_CG_CAIRO_BACKEND_WIN32) && \
    !defined( MULLE_CG_CAIRO_BACKEND_GL)
# define MULLE_CG_CAIRO_BACKEND_IMAGE
#endif

#define MULLE_CG_CAIRO_BACKEND_IMAGE_ID   1
#define MULLE_CG_CAIRO_BACKEND_XLIB_ID    2
#define MULLE_CG_CAIRO_BACKEND_QUARTZ_ID  3
#define MULLE_CG_CAIRO_BACKEND_WIN32_ID   4
#define MULLE_CG_CAIRO_BACKEND_GL_ID      5

#if defined( MULLE_CG_CAIRO_BACKEND_IMAGE)
# define MULLE_CG_CAIRO_BACKEND_KIND  MULLE_CG_CAIRO_BACKEND_IMAGE_ID
#elif defined( MULLE_CG_CAIRO_BACKEND_XLIB)
# define MULLE_CG_CAIRO_BACKEND_KIND  MULLE_CG_CAIRO_BACKEND_XLIB_ID
#elif defined( MULLE_CG_CAIRO_BACKEND_QUARTZ)
# define MULLE_CG_CAIRO_BACKEND_KIND  MULLE_CG_CAIRO_BACKEND_QUARTZ_ID
#elif defined( MULLE_CG_CAIRO_BACKEND_WIN32)
# define MULLE_CG_CAIRO_BACKEND_KIND  MULLE_CG_CAIRO_BACKEND_WIN32_ID
#else
# define MULLE_CG_CAIRO_BACKEND_KIND  MULLE_CG_CAIRO_BACKEND_GL_ID
#endif

#endif
