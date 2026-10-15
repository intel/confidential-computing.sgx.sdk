#
# Copyright(c) 2025-2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

# Patched libcxxrt source (git submodule; the superproject pins the commit). It is an untagged
# upstream master commit, so there is no PREP_CLONE_URL fallback: outside a git work tree the
# source has to be provided.
LIBCXXRT_SRC := libcxxrt_code
SRCDIR   := $(LIBCXXRT_SRC)/src
# Variant-local object/archive tree; avoids reusing LOAD/CF objects in default.
LIBCXXRT_BUILD := build_$(BUILD_VARIANT)
OBJDIR   := $(LIBCXXRT_BUILD)/obj
CPPRT    := $(LIBCXXRT_BUILD)/libcxxrt.a

CFLAGS   += $(ENCLAVE_CFLAGS)
CXXFLAGS += $(ENCLAVE_CXXFLAGS)

CPPFLAGS += -I$(COMMON_DIR)/inc           \
            -I$(COMMON_DIR)/inc/tlibc     \
            -I$(COMMON_DIR)/inc/stdc++    \
            -I$(COMMON_DIR)/inc/internal  \

CPPFLAGS += -I$(LINUX_SDK_DIR)/trts       \
            -I$(LINUX_SDK_DIR)/trts/linux \

# LIBCXXRT_NO_DEFAULT_TERMINATE_DIAGNOSTICS: diagnostics are written using printf but printf is not available in sgx_tcxx
# INTEL_SGX_MOD: apply Intel customizations for libcxxrt (SGX-native per-TCS exception
# state and an sgx_spinlock-backed emergency allocator, so sgx_tcxx does NOT depend on
# sgx_pthread even with the emergency exception allocator enabled)
CFLAGS   += -DLIBCXXRT_NO_DEFAULT_TERMINATE_DIAGNOSTICS -DINTEL_SGX_MOD
CXXFLAGS += -DLIBCXXRT_NO_DEFAULT_TERMINATE_DIAGNOSTICS -DINTEL_SGX_MOD

# Excluding memory.cc, noexception.cc and libelftc_dem_gnu3.c from compilation because they are not needed for tcxx build. Excluding
# unnecessary files from compilation narrows the attack surface
# Excluding noexception.cc file is necessary because both files (exception.cc and noexception.cc) contain an implementation of
# uncaught_exception() and uncaught_exceptions() functions. libcxxrt library can be built with or without exception support. For
# SGX needs, it is built with exception support
CC_SRCS  := $(filter-out $(SRCDIR)/memory.cc $(SRCDIR)/noexception.cc, $(wildcard $(SRCDIR)/*.cc))
C_SRCS   := $(filter-out $(SRCDIR)/libelftc_dem_gnu3.c, $(wildcard $(SRCDIR)/*.c))

CC_OBJS  := $(addprefix $(OBJDIR)/, $(notdir $(CC_SRCS:.cc=.o)))
C_OBJS   := $(addprefix $(OBJDIR)/, $(notdir $(C_SRCS:.c=.o)))

OBJS := $(sort $(C_OBJS) $(CC_OBJS))

vpath %.c $(SRCDIR)
vpath %.cc $(SRCDIR)

# Fetch/patch/stamp the source idempotently: set the inputs, then include the shared helper
# (it defines CHECK_SOURCE/NEED_PATCH and the prepare_code/check_stale/apply_patch targets).
PREP_SRC := $(LIBCXXRT_SRC)
PREP_PATCH := sgx_libcxxrt.patch
PREP_PROBE := $(SRCDIR)/exception.cc
# Opt-in "<file>:<marker>": a marker the patch adds to a TRACKED file, so a stamp left behind
# by a reverted checkout does not pass as "patched".
PREP_PATCHED_PROBE := src/exception.cc:sgx_disable_print.h
include ../prepare_submodule.mk

# Pin the default goal so reordering targets can't silently change what a bare `make` builds.
.DEFAULT_GOAL := all

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(C_OBJS): $(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -c  $(CFLAGS)   $(CPPFLAGS) $< -o $@

$(CC_OBJS): $(OBJDIR)/%.o: %.cc | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(CPPFLAGS) $< -o $@

.PHONY: all preparation
# The source lists above are globbed at parse time, and the patch adds src/sgx_disable_print.c.
# If the tree still needs fetching or patching, do that first, then build in a fresh make that
# globs the prepared tree. Once the tree is stamped, NEED_PATCH is empty and the build runs here.
ifeq ($(NEED_PATCH),)
all: check_stale $(CPPRT)
else
all: check_stale $(CHECK_SOURCE) $(NEED_PATCH)
	+$(Q)$(MAKE) --no-print-directory $(CPPRT)
endif

# Fetch (if needed) and patch the source without building; the top-level `make preparation`
# and `make servtd_attest_preparation` call this. Honors OFFLINE_BUILD.
preparation: check_stale apply_patch

$(CPPRT): $(OBJS)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rs $@ $(OBJS)

.PHONY: clean_legacy
# One-off: the pre-per-variant build compiled in-source and archived here. Paths
# are literal, never variables, so an overridden build dir cannot widen the delete.
clean_legacy:
	$(Q)$(RM) libcxxrt_code/src/*.o libcxxrt.a

.PHONY: clean
# Drops every flavor's tree, not just the one this pass built.
clean: clean_legacy
	$(Q)$(RM) -r $(addprefix build_,$(SGX_BUILD_VARIANTS))

