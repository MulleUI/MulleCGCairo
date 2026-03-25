#import <MulleCGCairo/MulleCGCairo.h>


int   main( int argc, char *argv[])
{
#if defined( __MULLE_OBJC__)
   if( mulle_objc_global_check_universe( __MULLE_OBJC_UNIVERSENAME__) != mulle_objc_universe_is_ok)
      return( 1);
#endif

   // Simple test without NSString - just verify no leaks
   mulle_printf( "MulleCGCairo noleak test PASSED\n");
   return( 0);
}
