#
# You rarely need to edit this file. To add or remove files in your
# project edit the "src" folders contents and run `mulle-sde reflect`
#
#
# A convenient way to add a new source file is:
#    mulle-sde add src/foo.m
#
cmake_minimum_required( VERSION 3.13...99.99)

project( MulleCGCairo VERSION 0.0.1 LANGUAGES C)

# if use embedded project with symlinks and you want to distribute their
# headers you probably need to turn this on
SET( RESOLVE_INSTALLABLE_HEADER_SYMLINKS OFF CACHE BOOL "Copy headers as files")

set( MULLE_PROJECT_TYPE "Library")

### mulle-sde environment

# add cmake module paths to search path
list( INSERT CMAKE_MODULE_PATH 0 "${CMAKE_CURRENT_SOURCE_DIR}/cmake/share")
list( INSERT CMAKE_MODULE_PATH 0 "${CMAKE_CURRENT_SOURCE_DIR}/cmake/reflect")
list( INSERT CMAKE_MODULE_PATH 0 "${CMAKE_CURRENT_SOURCE_DIR}/cmake")

include( Environment)

include( Files)

include( IDESupport OPTIONAL)

# Find Cairo via pkg-config
find_package( PkgConfig REQUIRED)
pkg_check_modules( CAIRO REQUIRED cairo)
message( STATUS "Cairo found: ${CAIRO_LIBRARIES}")
message( STATUS "Cairo include dirs: ${CAIRO_INCLUDE_DIRS}")


if( HEADER_PHASE)
   install( FILES ${INSTALL_PUBLIC_HEADERS}  DESTINATION "include/${PROJECT_NAME}")
   install( FILES ${INSTALL_PRIVATE_HEADERS} DESTINATION "include/${PROJECT_NAME}")
   install( FILES ${INSTALL_CMAKE_INCLUDES}  DESTINATION "include/${PROJECT_NAME}/cmake")

   # short cut out
   if( NOT COMPILE_PHASE AND NOT LINK_PHASE)
      return()
   endif()
endif()

if( LINK_PHASE)
   include( Dependencies OPTIONAL)
endif()

include( Library)

# use LIBRARY_COMPILE_TARGET for compiler options
target_compile_definitions( "${LIBRARY_COMPILE_TARGET}" PUBLIC)
# Add Cairo include directories to compile options so they're exported
foreach( dir ${CAIRO_INCLUDE_DIRS})
   target_compile_options( "${LIBRARY_COMPILE_TARGET}" PUBLIC "-I${dir}")
endforeach()
target_compile_options( "${LIBRARY_COMPILE_TARGET}" PUBLIC)

# use LIBRARY_LINK_TARGET for linker options
if( LINK_PHASE)
   target_link_libraries( "${LIBRARY_LINK_TARGET}" PRIVATE ${CAIRO_LIBRARIES})
   target_link_options( "${LIBRARY_LINK_TARGET}" PUBLIC)
endif()

include( InstallLibrary)

if( LINK_PHASE)
   include( AddSubdirectorySupport)
   include( FindPackageSupport)
endif()


include( FinalOutput OPTIONAL)
