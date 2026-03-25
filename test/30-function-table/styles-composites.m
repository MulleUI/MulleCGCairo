#import <MulleCGCairo/MulleCGCairo.h>
#include <MulleCG/CGFunctionTable.h>
#include <cairo/cairo.h>
#include <stdio.h>
#include <math.h>

#ifndef M_PI
# define M_PI 3.14159265358979323846
#endif

//
// Test: Style and composite operations
//
// Covers: strokeColor, lineCap, lineJoin, miterLimit, bezierTessellation,
//         shapeAntiAlias, globalAlpha, globalCompositeOperation,
//         globalCompositeBlendFunc, globalCompositeBlendFuncSeparate,
//         save, restore, reset, cancelFrame
//

extern CGFunctionTable   CGCairoFunctionTable;

int main( int argc, char *argv[])
{
   cairo_surface_t   *surface;
   cairo_t           *cr;
   CGSize            size;

   (void) argc;
   (void) argv;

   surface = cairo_image_surface_create( CAIRO_FORMAT_ARGB32, 128, 128);
   cr      = cairo_create( surface);
   size    = CGSizeMake( 128.0, 128.0);

   CGCairoFunctionTable.beginFrame( cr, size, 1.0);
   CGCairoFunctionTable.globalAlpha( cr, 1.0);

   //
   // strokeColor
   //
   CGCairoFunctionTable.strokeColor( cr, CGColorMake( 1.0, 0.0, 0.0, 1.0));
   CGCairoFunctionTable.strokeWidth( cr, 4.0);
   printf( "strokeColor: OK\n");

   //
   // lineCap variants: butt, round, square
   //
   CGCairoFunctionTable.lineCap( cr, CGLineCapButt);
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 10.0, 10.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 50.0, 10.0));
   CGCairoFunctionTable.stroke( cr);

   CGCairoFunctionTable.lineCap( cr, CGLineCapRound);
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 10.0, 20.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 50.0, 20.0));
   CGCairoFunctionTable.stroke( cr);

   CGCairoFunctionTable.lineCap( cr, CGLineCapSquare);
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 10.0, 30.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 50.0, 30.0));
   CGCairoFunctionTable.stroke( cr);
   printf( "lineCap: OK\n");

   //
   // lineJoin variants: miter(0), round(1), bevel(2)
   //
   CGCairoFunctionTable.lineJoin( cr, 0);  // miter
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 60.0, 10.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 80.0, 30.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 100.0, 10.0));
   CGCairoFunctionTable.stroke( cr);

   CGCairoFunctionTable.lineJoin( cr, 1);  // round
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 60.0, 40.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 80.0, 60.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 100.0, 40.0));
   CGCairoFunctionTable.stroke( cr);

   CGCairoFunctionTable.lineJoin( cr, 2);  // bevel
   CGCairoFunctionTable.beginPath( cr);
   CGCairoFunctionTable.moveTo( cr, CGPointMake( 60.0, 70.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 80.0, 90.0));
   CGCairoFunctionTable.lineTo( cr, CGPointMake( 100.0, 70.0));
   CGCairoFunctionTable.stroke( cr);
   printf( "lineJoin: OK\n");

   //
   // miterLimit
   //
   CGCairoFunctionTable.miterLimit( cr, 4.0);
   printf( "miterLimit: OK\n");

   //
   // bezierTessellation
   //
   CGCairoFunctionTable.bezierTessellation( cr, CGTessellationSubdivision);
   CGCairoFunctionTable.bezierTessellation( cr, CGTessellationAFD);
   printf( "bezierTessellation: OK\n");

   //
   // shapeAntiAlias
   //
   CGCairoFunctionTable.shapeAntiAlias( cr, YES);
   CGCairoFunctionTable.shapeAntiAlias( cr, NO);
   CGCairoFunctionTable.shapeAntiAlias( cr, YES);
   printf( "shapeAntiAlias: OK\n");

   //
   // composite operations: test multiple operator values
   //
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationSourceOver);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationSourceIn);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationSourceOut);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationAtop);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationDestinationOver);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationDestinationIn);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationDestinationOut);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationDestinationAtop);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationLighter);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationXOR);
   CGCairoFunctionTable.globalCompositeOperation( cr, CGCompositeOperationSourceOver);
   printf( "globalCompositeOperation: OK\n");

   //
   // blend functions with various factor combinations
   //
   CGCairoFunctionTable.globalCompositeBlendFunc( cr,
                                                  CGBlendFactorSrcAlpha,
                                                  CGBlendFactorOneMinusSrcAlpha);
   CGCairoFunctionTable.globalCompositeBlendFunc( cr,
                                                  CGBlendFactorZero,
                                                  CGBlendFactorOne);
   CGCairoFunctionTable.globalCompositeBlendFunc( cr,
                                                  CGBlendFactorDstColor,
                                                  CGBlendFactorZero);
   CGCairoFunctionTable.globalCompositeBlendFunc( cr,
                                                  CGBlendFactorSrcColor,
                                                  CGBlendFactorOneMinusSrcColor);
   printf( "globalCompositeBlendFunc: OK\n");

   CGCairoFunctionTable.globalCompositeBlendFuncSeparate( cr,
                                                          CGBlendFactorSrcAlpha,
                                                          CGBlendFactorOneMinusSrcAlpha,
                                                          CGBlendFactorOne,
                                                          CGBlendFactorZero);
   printf( "globalCompositeBlendFuncSeparate: OK\n");

   //
   // save / restore / reset
   //
   CGCairoFunctionTable.save( cr);
   CGCairoFunctionTable.fillColor( cr, CGColorMake( 0.0, 1.0, 0.0, 1.0));
   CGCairoFunctionTable.restore( cr);
   printf( "save/restore: OK\n");

   CGCairoFunctionTable.reset( cr);
   printf( "reset: OK\n");

   //
   // cancelFrame (begin then cancel)
   //
   CGCairoFunctionTable.beginFrame( cr, size, 1.0);
   CGCairoFunctionTable.cancelFrame( cr);
   printf( "cancelFrame: OK\n");

   // need a proper frame to endFrame
   CGCairoFunctionTable.beginFrame( cr, size, 1.0);
   CGCairoFunctionTable.endFrame( cr);

   cairo_destroy( cr);
   cairo_surface_destroy( surface);

   printf( "Style and composite operations work!\n");
   return( 0);
}
