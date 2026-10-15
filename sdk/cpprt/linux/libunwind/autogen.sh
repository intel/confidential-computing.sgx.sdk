#!/bin/sh

test -n "$srcdir" || srcdir=`dirname "$0"`
test -n "$srcdir" || srcdir=.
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
if srcdir_needs_prep; then
  rm -f "$prepared"
  (
    cd "$srcdir" &&
    autoreconf --force -v --install
  ) || exit
else
  echo "autogen.sh: $srcdir is already prepared; not running autoreconf"
fi

# VPATH configure fails if the *source tree* has legacy in-tree configure/libtool
# outputs. This cleanup is source-tree-only ($srcdir/...) and does NOT touch
# variant build dirs (e.g. linux/libunwind_build_*).
#
# In normal incremental builds this script is skipped by sdk/cpprt/Makefile when
# the variant archive already exists, so this cleanup only runs on reconfigure.
rm -f "$srcdir/config.status" "$srcdir/config.log" "$srcdir/config.cache" \
  "$srcdir/Makefile" "$srcdir/src/Makefile" "$srcdir/include/config.h"
rm -rf "$srcdir/src/.libs"
rm -f "$srcdir/src"/libunwind*.la
find "$srcdir/src" -type f \( -name '*.lo' -o -name '*.o' \) -delete

CFLAGS="$CFLAGS -std=c99 -fno-builtin -DHAVE_SGX=1 -fPIC -DUNW_LOCAL_ONLY -fdebug-prefix-map=$(pwd)=/libunwind"
# Remove duplicated compiler options and filter out `-nostdinc'
CFLAGS=`echo $CFLAGS | tr ' ' '\n' | grep -v nostdinc | tr '\n' ' '`
export CFLAGS

#Insert following codes into configure after add "-mfunction-return=thunk-extern -mindirect-branch-register" option, Or the "checking whether the C compiler works..." check will fail
#Insert following codes into configure after add "-mfunction-return=thunk-extern -mindirect-branch-register" option, Or the "checking whether we are cross compiling... " check will fail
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

  line_end=`grep -n "\"checking whether we are cross compiling... \"" "$srcdir/configure" | cut -d: -f 1`
  line_start=`expr $line_end - 30`  #Search an scope
  sed -i "${line_start},${line_end} s/^_ACEOF/#pragma GCC push_options\r\n#pragma GCC optimize (\"-fomit-frame-pointer\")\r\nvoid __x86_return_thunk(){__asm__(\"ret\\\n\\\t\");}\r\nvoid __x86_indirect_thunk_rax(){__asm__(\"jmp \*%rax\\\n\\\t\");}\r\n#pragma GCC pop_options\r\n_ACEOF/" "$srcdir/configure"
fi

# Written last, once the configure patch above is in place.
test -f "$prepared" || touch "$prepared"

# Lock stays held through configure: it reads the shared $srcdir autotools output
# (configure, */Makefile.in, aclocal.m4, config/) that another variant's autoreconf
# would regenerate underneath it. A failed configure must fail this script: the
# caller only marks the build directory configured when it succeeds.
test -n "$NOCONFIGURE" || "$srcdir/configure" --enable-shared=no \
                                              --disable-block-signals \
                                              --enable-debug=no \
                                              --enable-debug-frame=no \
                                              --enable-coredump=no \
                                              --enable-ptrace=no \
                                              --enable-setjmp=no \
                                              --disable-tests    \
                                              --enable-cxx-exceptions || exit

unlock_srcdir

# The enclave edit to the generated include/config.h (HAVE_MINCORE) is not made
# here: configure runs sgx_config_h.sh as that header's config.status command
# (see configure.ac), so it also survives a later regeneration by automake's rules.
