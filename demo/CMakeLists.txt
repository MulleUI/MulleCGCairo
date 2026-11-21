cmake_minimum_required( VERSION 3.13...99.99)

project( demo C)

set( MULLE_PROJECT_TYPE "Executable")

### mulle-sde environment

# add cmake module paths to search path
list( INSERT CMAKE_MODULE_PATH 0 "${CMAKE_CURRENT_SOURCE_DIR}/cmake/share")
list( INSERT CMAKE_MODULE_PATH 0 "${CMAKE_CURRENT_SOURCE_DIR}/cmake/reflect")
list( INSERT CMAKE_MODULE_PATH 0 "${CMAKE_CURRENT_SOURCE_DIR}/cmake")


include( Environment)

include( Files)

# Cairo headers are needed when the demo compiles the MulleCGCairo backend
# sources directly. The generated cairo library entry only provides the link
# library, not pkg-config's include paths (cairo, freetype2, pixman, ...).
find_package( PkgConfig REQUIRED)
pkg_check_modules( CAIRO REQUIRED cairo)
pkg_check_modules( FREETYPE REQUIRED freetype2)
foreach( dir ${CAIRO_INCLUDE_DIRS})
   include_directories( "${dir}")
endforeach()
foreach( dir ${FREETYPE_INCLUDE_DIRS})
   include_directories( "${dir}")
endforeach()
# The demo compiles the Cairo backend sources directly, so the direct
# FreeType symbols need an explicit link (libcairo alone is not enough).
link_libraries( ${FREETYPE_LIBRARIES})

# TEMPORARY: the local MulleFoundation-startup checkout predates the current
# stage2 layout. Link already-built MulleFoundation-startup plus the
# MulleFoundation/MulleFoundationBase libraries until that dependency is
# refreshed.
find_library( MULLE_FOUNDATION_STARTUP_LIBRARY NAMES MulleFoundation-startup
   PATHS "${DEPENDENCY_DIR}/Debug/lib"
         "/home/nat/.mulle/var/cache/sde/mulle-pq-15c30c02/dependency/Debug/lib"
   NO_DEFAULT_PATH)
find_library( MULLE_FOUNDATION_LIBRARY NAMES MulleFoundation
   PATHS "${DEPENDENCY_DIR}/Debug/lib"
         "/home/nat/.mulle/var/cache/sde/mulle-pq-15c30c02/dependency/Debug/lib"
   NO_DEFAULT_PATH)
find_library( MULLE_FOUNDATION_BASE_LIBRARY NAMES MulleFoundationBase
   PATHS "${DEPENDENCY_DIR}/Debug/lib"
         "/home/nat/.mulle/var/cache/sde/mulle-pq-15c30c02/dependency/Debug/lib"
   NO_DEFAULT_PATH)

include( IDESupport OPTIONAL)

include( Dependencies OPTIONAL)

if( MULLE_FOUNDATION_STARTUP_LIBRARY)
   if( MULLE_FOUNDATION_LIBRARY)
      list( APPEND ALL_LOAD_DEPENDENCY_LIBRARIES ${MULLE_FOUNDATION_LIBRARY})
   endif()
   if( MULLE_FOUNDATION_BASE_LIBRARY)
      list( APPEND ALL_LOAD_DEPENDENCY_LIBRARIES ${MULLE_FOUNDATION_BASE_LIBRARY})
   endif()
   list( APPEND STARTUP_ALL_LOAD_DEPENDENCY_LIBRARIES ${MULLE_FOUNDATION_STARTUP_LIBRARY})
endif()

foreach( SOURCE ${SOURCES})
   # get rid off src/main- prefix and .m suffix
   #             offset 9  length -9 - 2
   # ignore library "main.c" and "main.m" files, just in case
   #
   if( NOT (SOURCE MATCHES ".*/main\\.[cm]$"))
      if( SOURCE MATCHES "^src/main-")
         list( APPEND DEMO_MAIN_SOURCES "${SOURCE}")
      else()
         list( APPEND DEMO_OTHER_SOURCES "${SOURCE}")
      endif()
   endif()
endforeach()

foreach( MAIN_SOURCE ${DEMO_MAIN_SOURCES})
   string( LENGTH "${MAIN_SOURCE}" MAIN_SOURCE_LENGTH)
   math( EXPR MAIN_SOURCE_LENGTH "${MAIN_SOURCE_LENGTH} - 11")
   string( SUBSTRING "${MAIN_SOURCE}" 9 ${MAIN_SOURCE_LENGTH} EXECUTABLE_NAME)

   set( SOURCES "${MAIN_SOURCE}" ${DEMO_OTHER_SOURCES})
   include( Executable)
   include( InstallExecutable)
   include( FinalOutput OPTIONAL)
   # only for Executable
   include( Motd OPTIONAL)
endforeach()

