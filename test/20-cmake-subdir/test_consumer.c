#include "include.h"

#include <stdio.h>

int main(void)
{
   uint32_t version;

   version = mulle_core_all_load_get_version();
   if( version < 2048)
   {
      fprintf( stderr, "unexpected version %u\n", version);
      return( 1);
   }

   printf("mulle-core-all-load version seems ok\n");
   printf("Force-link test completed\n");

   return( 0);
}
