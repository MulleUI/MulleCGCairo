//
//  _MulleCGBackend.h
//  MulleCGCairo
//
//  Copyright (c) 2026 Nat! - Mulle kybernetiK.
//  All rights reserved.
//
//
//  Redistribution and use in source and binary forms, with or without
//  modification, are permitted provided that the following conditions are met:
//
//  Redistributions of source code must retain the above copyright notice, this
//  list of conditions and the following disclaimer.
//
//  Redistributions in binary form must reproduce the above copyright notice,
//  this list of conditions and the following disclaimer in the documentation
//  and/or other materials provided with the distribution.
//
//  Neither the name of Mulle kybernetiK nor the names of its contributors
//  may be used to endorse or promote products derived from this software
//  without specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
//  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
//  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
//  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
//  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
//  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
//  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//  POSSIBILITY OF SUCH DAMAGE.
//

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
