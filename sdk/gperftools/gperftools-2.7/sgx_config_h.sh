#!/bin/sh
#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#
# Enclave edits to the configure-generated src/config.h.
#
# configure.ac registers this as the config.status command for src/config.h, so
# it runs every time config.status writes that header: during configure, and
# again whenever automake's rebuild rules regenerate the header in an existing
# build directory (e.g. `config.status --recheck` after the shared configure
# became newer). Editing the header from autogen.sh instead lost the edits on
# such a regeneration.
#
# usage: sgx_config_h.sh <config.h> [DEBUG]

set -e

config_h=$1
test -f "$config_h"

# config.status hands over a freshly generated header; this only guards a manual rerun.
if grep -q '^#ifdef TCMALLOC_SGX$' "$config_h"; then
    exit 0
fi

#must remove this attribute define in generated config.h, or can't debug tcmalloc with sgx-gdb
if [ "$2" = "DEBUG" ]
then
    sed -i 's/#define HAVE___ATTRIBUTE__ 1/\/\/#define HAVE___ATTRIBUTE__ 1/g' "$config_h"
fi

#must remove "HAVE_SYS_SYSCALL_H" "HAVE_MMAP" "HAVE_PROGRAM_INVOCATION_NAME"
sed -i 's/#define HAVE_SYS_SYSCALL_H/\/\/#define HAVE_SYS_SYSCALL_H/g' "$config_h"
sed -i 's/#define HAVE_MMAP/\/\/#define HAVE_MMAP/g' "$config_h"
sed -i 's/#define HAVE_PROGRAM_INVOCATION_NAME/\/\/#define HAVE_PROGRAM_INVOCATION_NAME/g' "$config_h"

#Insert SGX special codes into config.h
################################
#  #ifdef TCMALLOC_SGX
#  #include <sgx_trts.h>
#  #include <sgx_thread.h>
#  #include <sgx_spinlock.h>
#  enum {PTHREAD_ONCE_INIT = 0};
#  #define pthread_once_t long
#  #define pthread_key_t sgx_thread_t
#  #define pthread_t sgx_thread_t
#  #define pthread_self sgx_thread_self
#  /*SGX special, implemented in sgx_utils.cc*/
#  extern "C" char *getenv(const char *name);
#  extern "C" int GetSystemCPUsCount();
#  enum { STDIN_FILENO = 0, STDOUT_FILENO = 1, STDERR_FILENO = 2 };
#  extern "C" size_t write(int fd, const void *buf, size_t count);
#  extern "C" int getpagesize();  //it didn't delare include enclave's <unistd.h>
#  #endif
################################
sed -i '/#endif  \/\* #ifndef GPERFTOOLS_CONFIG_H_ \*\//i#ifdef TCMALLOC_SGX' "$config_h"
sed -i '/#ifdef TCMALLOC_SGX/a#include <sgx_trts.h>' "$config_h"
sed -i '/#include <sgx_trts.h>/a#include <sgx_thread.h>' "$config_h"
sed -i '/#include <sgx_thread.h>/a#include <sgx_spinlock.h>' "$config_h"
sed -i '/#include <sgx_spinlock.h>/aenum {PTHREAD_ONCE_INIT = 0};' "$config_h"
sed -i '/enum {PTHREAD_ONCE_INIT = 0};/a#define pthread_once_t long' "$config_h"
sed -i '/#define pthread_once_t long/a#define pthread_key_t sgx_thread_t' "$config_h"
sed -i '/#define pthread_key_t sgx_thread_t/a#define pthread_t sgx_thread_t' "$config_h"
sed -i '/#define pthread_t sgx_thread_t/a#define pthread_self sgx_thread_self' "$config_h"
sed -i '/#define pthread_self sgx_thread_self/a\/\*SGX special, implemented in sgx_utils.cc\*\/' "$config_h"
sed -i '/\/\*SGX special, implemented in sgx_utils.cc\*\//aextern "C" char \*getenv(const char \*name);' "$config_h"
sed -i '/extern "C" char \*getenv(const char \*name);/aextern "C" int GetSystemCPUsCount();' "$config_h"
sed -i '/extern "C" int GetSystemCPUsCount();/aenum { STDIN_FILENO = 0, STDOUT_FILENO = 1, STDERR_FILENO = 2 };' "$config_h"
sed -i '/enum { STDIN_FILENO = 0, STDOUT_FILENO = 1, STDERR_FILENO = 2 };/aextern "C" size_t write(int fd, const void \*buf, size_t count);' "$config_h"
sed -i '/extern "C" size_t write(int fd, const void \*buf, size_t count);/aextern "C" int getpagesize\(\);' "$config_h"
sed -i '/extern "C" int getpagesize();/a#endif  \/\* #ifdef TCMALLOC_SGX \*\/' "$config_h"

# A silently missed edit would only surface later as an obscure compile error.
grep -q '^#endif  /\* #ifdef TCMALLOC_SGX \*/$' "$config_h"
! grep -q '^#define HAVE_MMAP' "$config_h"
