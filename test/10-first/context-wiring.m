#import <MulleCG/MulleCG.h>

@interface FakeOSContext : NSObject <UIOSGraphicsContext>
@end

@implementation FakeOSContext

- (UIGraphicsBackend) backend
{
   return( UIGraphicsBackendDefault);
}

- (NSThread *) activeThread
{
   return( [NSThread currentThread]);
}

@end


int main( int argc, char *argv[])
{
   CGContext       *context;
   FakeOSContext   *fake;

   (void) argc;
   (void) argv;

   @autoreleasepool
   {
      fake = [FakeOSContext instance];
      context = [[[CGContext alloc] initWithOSGraphicsContext:fake
                                                      shareID:0
                                                      options:0] autorelease];
      if( ! context)
      {
         printf( "contextInit: FAILED\n");
         return( 1);
      }

      if( ! [context backendContext])
      {
         printf( "backendWiring: FAILED\n");
         return( 1);
      }
      printf( "backendWiring: OK\n");
   }
   return( 0);
}
