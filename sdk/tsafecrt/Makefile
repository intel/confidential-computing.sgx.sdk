#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

# Per-variant object directory (BUILD_DIR is set per-variant in buildenv.mk)
OBJDIR := $(BUILD_DIR)/obj/tsafecrt

CFLAGS   += $(ENCLAVE_CFLAGS) -D _LIBSAFECRT_SGX_CONFIG -Werror=format-security
CFLAGS   += -std=c99
CXXFLAGS += $(ENCLAVE_CXXFLAGS) -Werror=format-security

CPPFLAGS += -I.                          \
            -I$(COMMON_DIR)/inc          \
            -I$(COMMON_DIR)/inc/tlibc    \
            -I$(COMMON_DIR)/inc/internal \
            -I$(LINUX_SDK_DIR)/tsafecrt/pal/inc      \


ifneq ($(ARCH), x86)
CFLAGS += -D _WIN64
endif

LIB_NAME = $(BUILD_DIR)/libsgx_tsafecrt.a
LIBC_SRCS := $(wildcard pal/src/safecrt/*.c)
LIBCPP_SRCS := $(wildcard pal/src/*.cpp)

# Preserve directory structure in object output
LIB_OBJS := $(patsubst %.c,$(OBJDIR)/%.o,$(LIBC_SRCS))
LIB_OBJS += $(patsubst %.cpp,$(OBJDIR)/%.o,$(LIBCPP_SRCS))
LIB_OBJS := $(sort $(LIB_OBJS))


.PHONY: all
all: $(LIB_NAME)

$(LIB_NAME): $(LIB_OBJS) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rcs $@ $^

$(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(Q)$(MKDIR) $(dir $@)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC)  $(CFLAGS)   $(CPPFLAGS) -c $< -o $@

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(Q)$(MKDIR) $(dir $@)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(CPPFLAGS) -c $< -o $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@
   
.PHONY: clean
clean:
	$(Q)$(RM) -r $(OBJDIR) $(LIB_NAME)
