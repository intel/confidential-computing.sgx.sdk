# Copyright(c) 2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause

# Build verbosity. `make V=1` prints every command line in full:
#   - recipe lines the makefiles keep quiet by default are prefixed with $(Q)
#     (`@` normally, empty under V=1). A bare `@` is reserved for lines that
#     only print a message (echo, printf, exit);
#   - the CMake-generated sub-builds (libcbor, OpenMP, protobuf/abseil,
#     GoogleTest) are switched to verbose through VERBOSE, which they read
#     from the environment;
#   - the few sub-builds whose stderr goes to a log file by default print it
#     on the console (SUBMAKE_STDERR in sdk/Makefile.source).
# VERBOSE=1, CMake's own switch, is accepted as an alias of V=1. VERBOSE
# belongs to CMake: never assign it anything other than a non-empty "be
# verbose" value, or `make VERBOSE=1` stops working for those sub-builds.
# Neither knob changes what is built, only what is printed.
# Any non-empty VERBOSE turns it on, even VERBOSE=0 or one inherited from the
# environment. That is what CMake's generated makefiles do too (`$(VERBOSE).SILENT:`),
# so keep the test below as it is rather than narrowing it to `filter 1`.
#
# Included by buildenv.mk, and directly by the few makefiles that run without it.
ifneq ($(filter 1,$(V))$(VERBOSE),)
    Q :=
    export VERBOSE := 1
else
    Q := @
endif
