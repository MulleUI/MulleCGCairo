#import <MulleCGCairo/MulleCGCairo.h>
#include <stdio.h>

//
// MulleCGCairo API test - NOT a direct Cairo test
// 
// This test will verify MulleCGCairo's API works correctly.
// We should NOT include <cairo.h> here - that's an implementation detail
// that MulleCGCairo wraps.
//
// Once we implement CGFunctionTable+cairo, this test will:
// 1. Create a CGContext
// 2. Draw a rectangle via CGContext API
// 3. Verify the result
//
// For now, this is just a placeholder that will be expanded as we
// implement the backend following TDD.
//

int main(int argc, char *argv[])
{
   // TODO: Once we implement CGContext+cairo:
   // CGContext *context = CGContextCreate(...);
   // CGContextSetFillColor(context, red);
   // CGContextFillRect(context, rect);
   // verify result
   
   printf("MulleCGCairo API test placeholder\n");
   printf("TODO: Implement CGContext creation and drawing\n");
   return 0;
}
