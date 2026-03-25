#import <MulleCGCairo/MulleCGCairo.h>
#include <stdio.h>

//
// Simplest possible test - just verify the library links
//
// This test doesn't actually use Cairo yet. It just verifies that:
// 1. MulleCGCairo library is built and linkable
// 2. Basic project infrastructure works
//
// Once we implement the CGFunctionTable, we'll add real Cairo tests.
//

int main(int argc, char *argv[])
{
   printf("MulleCGCairo library test PASSED\n");
   return 0;
}
