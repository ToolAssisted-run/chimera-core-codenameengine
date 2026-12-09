/* xlocale.h - for the guest build only. hxcpp includes it on a C library
 * that is not glibc; musl has no such header, and keeps locale_t in
 * <locale.h>. */
#ifndef CHIMERA_XLOCALE_H
#define CHIMERA_XLOCALE_H
#include <locale.h>
#endif
