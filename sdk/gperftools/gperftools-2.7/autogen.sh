#!/bin/sh

srcdir=`dirname $0`
[ -z "$srcdir" ] && srcdir=.
# Resolve an absolute path to the source tree so this script supports
# out-of-tree (VPATH) builds: it may be invoked from a separate per-variant
# build directory (e.g. ../gperftools-2.7/autogen.sh from build_linuxLOAD).
# Source-tree preparation (autoreconf, configure patching) happens in
# $srcdir, while configure/build/config.h patching happen in the current
# (build) directory.
srcdir=`cd "$srcdir" && pwd`

# The source tree is shared by every variant, so preparing it concurrently would
# corrupt it. flock is the guard; without it we still build, just unserialised.
if command -v flock >/dev/null 2>&1; then
  exec 9>"$srcdir/.sgx-autogen.lock"
  flock 9
  unlock_srcdir() { flock -u 9; }
else
  echo "WARNING: 'flock' not found; preparing the shared source tree without a lock."
  echo "         Install util-linux, or build one mitigation variant at a time."
  unlock_srcdir() { :; }
fi

ORIGDIR=`pwd`

# The shared source tree is prepared (autoreconf, then the configure patch below)
# only when it has not been yet, or an autotools input changed since. Preparing
# it again for every variant rewrote configure under the variants already
# configured, so their next make re-ran configure and rebuilt them from scratch.
prepared="$srcdir/.sgx-autogen.prepared"
srcdir_needs_prep() {
  test -f "$prepared" && test -f "$srcdir/configure" || return 0
  test -n "$(find "$srcdir" -newer "$prepared" \( -name configure.ac -o -name Makefile.am \
               -o -name '*.m4' -o -name autogen.sh \) -print)"
}
# autoreconf regenerates configure from configure.ac; it must run in the
# source tree and is variant-independent.
if srcdir_needs_prep; then
  rm -f "$prepared"
  ( cd "$srcdir" && autoreconf -i ) || exit
else
  echo "autogen.sh: $srcdir is already prepared; not running autoreconf"
fi

# A previous in-tree build leaves config.status/Makefile/src/config.h in the
# source tree. An out-of-tree (VPATH) configure rejects that with "source
# directory already configured; run make distclean there first", so remove just
# those configure outputs before configuring into the build directory. (A full
# `make distclean` is intentionally avoided: it would also delete configure-
# generated files that are checked in, e.g. src/windows/gperftools/tcmalloc.h.)
rm -f "$srcdir/config.status" "$srcdir/Makefile" "$srcdir/src/config.h"

if [ "$1" = "DEBUG" ] 
then
    COMMON_FLAGS="-DTCMALLOC_SGX_DEBUG"
fi

COMMON_FLAGS="$COMMON_FLAGS -DNO_HEAP_CHECK -DTCMALLOC_SGX -DTCMALLOC_NO_ALIASES"

CFLAGS="$CFLAGS $ENCLAVE_CFLAGS $COMMON_FLAGS"
CXXFLAGS="$CXXFLAGS $ENCLAVE_CXXFLAGS $COMMON_FLAGS"
CPPFLAGS="-I../../../common/inc -I../../../common/inc/tlibc -I../../../common/inc/internal/ -I../../../sdk/tlibcxx/include -I../../../sdk/trts/"
#if echo $CFLAGS | grep -q -- '-m32'; then
   HOST_OPT='--host=i386-linux-gnu'
#fi
export CFLAGS
export CXXFLAGS
export CPPFLAGS
 
#Insert following codes into configure after add "-mfunction-return=thunk-extern -mindirect-branch-register" option, Or the "checking whether the C compiler works..." check will fail
#  #pragma GCC push_options
#  #pragma GCC optimize ("-fomit-frame-pointer")
#  void __x86_return_thunk()
#  {
#      __asm__("ret\n\t");
#  }
#  void __x86_indirect_thunk_rax()
#  {
#      __asm__("jmp *%rax\n\t");
#  }
#  #pragma GCC pop_options 
line=`grep -n "__x86_return_thunk()" "$srcdir/configure" | cut -d: -f 1`
if [ -n "$line" ]; then
  echo "__x86_return_thunk() already exist..."
else
  line_end=`grep -n "\"checking whether the C compiler works... \"" "$srcdir/configure" | cut -d: -f 1`
  line_start=`expr $line_end - 30`  #Search an scope
  sed -i "${line_start},${line_end} s/^_ACEOF/#pragma GCC push_options\r\n#pragma GCC optimize (\"-fomit-frame-pointer\")\r\nvoid __x86_return_thunk(){__asm__(\"ret\\\n\\\t\");}\r\nvoid __x86_indirect_thunk_rax(){__asm__(\"jmp \*%rax\\\n\\\t\");}\r\n#pragma GCC pop_options\r\n_ACEOF/" "$srcdir/configure"
fi

# Written last, once the configure patch above is in place.
test -f "$prepared" || touch "$prepared"

# Lock stays held through configure: it reads the shared $srcdir autotools output
# (configure, Makefile.in, aclocal.m4) that another variant's autoreconf would
# regenerate underneath it. A failed configure must fail this script: the caller
# only marks the build directory configured when it succeeds.
$srcdir/configure $HOST_OPT --enable-shared=no \
   --with-pic \
   --disable-cpu-profiler \
   --disable-heap-profiler       \
   --disable-heap-checker \
   --disable-debugalloc \
   --enable-minimal || exit

unlock_srcdir

# The enclave edits to the generated src/config.h are not made here: configure
# runs sgx_config_h.sh as that header's config.status command (see configure.ac),
# so they also survive a later regeneration of the header by automake's rules.
