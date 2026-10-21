#ifndef _SYS_TIME_H
#define _SYS_TIME_H

/*
 * OpenSSL 3.5's e_ostime.h includes <sys/time.h>, which is not provided by
 * the SGX trusted libc. The sample's <sys/select.h> already defines timeval
 * using the trusted libc types, so this compatibility header exposes that
 * definition through the include path expected by OpenSSL. This is a
 * sample-local adapter, not a platform header; remove it when the trusted
 * libc provides <sys/time.h> or OpenSSL no longer requires it.
 */
#include <sys/select.h>

#endif
