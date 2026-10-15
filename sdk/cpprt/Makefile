#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

LINUXDIR       := linux
OBJDIR         := $(BUILD_DIR)/obj/cpprt
CPPRT          := $(BUILD_DIR)/libcpprt.a
LIBCXXRT_LIB   := $(LINUX_EXTERNAL_DIR)/libcxxrt/build_$(BUILD_VARIANT)/libcxxrt.a
LIBCXXRT_OBJDIR := $(OBJDIR)/libcxxrt_objs
LIBCXXRT_STAMP := $(LIBCXXRT_OBJDIR)/.stamp
# Keep libunwind build dirs at the same depth as the source tree so its
# configure-generated relative include paths continue to resolve.
LIBUNWIND_BUILD_PREFIX := $(LINUXDIR)/libunwind_build_
LIBUNWIND_BUILD := $(LIBUNWIND_BUILD_PREFIX)$(BUILD_VARIANT)
LIBUNWIND_LIB := $(LIBUNWIND_BUILD)/src/.libs/libunwind.a
LIBUNWIND_CONFIGURED := $(LIBUNWIND_BUILD)/sgx-configured.stamp

CFLAGS   += $(ENCLAVE_CFLAGS) -Werror=format-security
CXXFLAGS += $(ENCLAVE_CXXFLAGS) -Werror=format-security

CPPFLAGS += -I$(COMMON_DIR)/inc           \
            -I$(COMMON_DIR)/inc/tlibc     \
            -I$(COMMON_DIR)/inc/stdc++    \
            -I$(COMMON_DIR)/inc/internal  \

CPPFLAGS += -I$(LINUX_SDK_DIR)/trts       \
            -I$(LINUX_SDK_DIR)/trts/linux \

# DLIBCXXRT_NO_DEFAULT_TERMINATE_DIAGNOSTICS: diagnostics are written using printf but printf is not available in sgx_tcxx
# Note: the emergency exception allocator is enabled (see external/libcxxrt); it is
# backed by an sgx_spinlock, so sgx_tcxx does NOT depend on sgx_pthread.
CFLAGS   += -DLIBCXXRT_NO_DEFAULT_TERMINATE_DIAGNOSTICS
CXXFLAGS += -DLIBCXXRT_NO_DEFAULT_TERMINATE_DIAGNOSTICS

CPP_SRCS := $(wildcard memory_manage/new*.cpp) \
            $(wildcard memory_manage/delete*.cpp)
CPP_SRCS += tcxx_version.cpp

CC_SRCS  := $(wildcard $(LINUXDIR)/*.cc)
C_SRCS   := $(wildcard $(LINUXDIR)/*.c)

CPP_OBJS := $(addprefix $(OBJDIR)/, $(notdir $(CPP_SRCS:.cpp=.o)))
CC_OBJS  := $(addprefix $(OBJDIR)/, $(notdir $(CC_SRCS:.cc=.o)))
C_OBJS   := $(addprefix $(OBJDIR)/, $(notdir $(C_SRCS:.c=.o)))

OBJS := $(sort $(CPP_OBJS) $(C_OBJS) $(CC_OBJS))

vpath %.c $(LINUXDIR)
vpath %.cc $(LINUXDIR)
vpath %.cpp memory_manage .

$(OBJDIR):
	$(Q)$(MKDIR) $(OBJDIR)

$(LIBCXXRT_STAMP): $(OBJDIR) $(LIBCXXRT_LIB)
	$(Q)$(RM) -r $(LIBCXXRT_OBJDIR)
	$(Q)$(MKDIR) $(LIBCXXRT_OBJDIR)
	$(call SAY,AR,=>,$@)
	$(Q)cd $(LIBCXXRT_OBJDIR) && $(AR) x $(LIBCXXRT_LIB)
	$(Q)touch $(LIBCXXRT_STAMP)

$(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -c  $(CFLAGS)   $(CPPFLAGS) $< -o $@

$(OBJDIR)/%.o: %.cc | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(CPPFLAGS) $< -o $@

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(CPPFLAGS) $< -o $@


.PHONY: all
all: $(CPPRT)

# File target, not phony: the copy reruns only when the source header changes.
$(LIBUNWIND_DIR)/include/pthread_compat.h: linux/pthread_compat.h
	$(Q)$(CP) $< $@

.PHONY: prepare-libunwind
prepare-libunwind: $(LIBUNWIND_DIR)/include/pthread_compat.h

$(LIBCXXRT_LIB):
	$(MAKE) -C $(LINUX_EXTERNAL_DIR)/libcxxrt

$(CPPRT): $(OBJS) $(LIBCXXRT_STAMP) prepare-libunwind libunwind | $(BUILD_DIR)
	$(Q)$(CP) $(LIBUNWIND_LIB) $(CPPRT)
	$(call SAY,AR,=>,$@)
	$(Q)LIBCXXRT_OBJ="$(wildcard $(LIBCXXRT_OBJDIR)/*.o)"; \
	$(AR) rs $@ $(OBJS) $$LIBCXXRT_OBJ

.PHONY: libunwind
# autogen.sh/configure read pthread_compat.h, so the copy has to land first.
# Fast path: once this variant's build dir is configured, skip autogen/configure
# entirely and keep the incremental outputs intact. autogen.sh only runs on a cache
# miss, i.e. the first build for this variant. The stamp is written only after
# autogen.sh succeeds; a tree configured before the stamp existed configures once
# more, which replaces an include/config.h that lost its SGX edit. src/Makefile is
# checked too: autotools' own `make distclean` there removes it first (and stops
# right after, at the unconfigured tests/) but leaves the stamp.
# Nothing in libunwind's `all` depends on include/config.h, so it is brought up to
# date first: a header removed because its SGX edit failed gets regenerated.
libunwind: prepare-libunwind
	$(Q)$(MKDIR) $(LIBUNWIND_BUILD)
	$(call SAY,GEN,=>,$(LIBUNWIND_LIB))
	$(Q){ test -f $(LIBUNWIND_CONFIGURED) && test -f $(LIBUNWIND_BUILD)/src/Makefile; } || ( rm -f $(LIBUNWIND_CONFIGURED) && (cd $(LIBUNWIND_BUILD) && CFLAGS="$(CFLAGS)" $(LIBUNWIND_DIR)/autogen.sh) && touch $(LIBUNWIND_CONFIGURED) )
	$(MAKE) -C $(LIBUNWIND_BUILD) include/config.h AM_DEFAULT_VERBOSITY=0
	$(MAKE) -C $(LIBUNWIND_BUILD) -j$(shell nproc) AM_DEFAULT_VERBOSITY=0

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
# Every flavor's build tree goes, not just this pass's: the autotools output below
# ($(LIBUNWIND_DIR)/config, configure, *.in) is shared by all of them, so leaving one
# behind would strand a build dir whose Makefile re-triggers the maintainer rules.
clean:
	$(Q)$(RM) -r $(CPPRT) $(OBJDIR)
	$(Q)$(RM) -r $(addprefix $(LIBUNWIND_BUILD_PREFIX),$(SGX_BUILD_VARIANTS))
	$(Q)$(RM) -r $(LIBUNWIND_DIR)/INSTALL             \
              $(LIBUNWIND_DIR)/Makefile.in         \
              $(LIBUNWIND_DIR)/aclocal.m4          \
              $(LIBUNWIND_DIR)/autom4te.cache/     \
              $(LIBUNWIND_DIR)/config/             \
              $(LIBUNWIND_DIR)/configure           \
              $(LIBUNWIND_DIR)/doc/Makefile.in     \
              $(LIBUNWIND_DIR)/include/pthread_compat.h \
              $(LIBUNWIND_DIR)/src/Makefile.in   \
              $(LIBUNWIND_DIR)/Makefile          \
              $(LIBUNWIND_DIR)/m4                  \
              $(LIBUNWIND_DIR)/.sgx-autogen.prepared

