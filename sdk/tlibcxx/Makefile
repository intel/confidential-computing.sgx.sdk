#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

OBJDIR := $(BUILD_DIR)/obj/tlibcxx

CFLAGS   += $(ENCLAVE_CFLAGS) -Werror=format-security
CXXFLAGS += $(ENCLAVE_CXXFLAGS) -Werror=format-security

CPPFLAGS += -I./include \
            -I$(COMMON_DIR)/inc       \
            -I$(COMMON_DIR)/inc/stdc++ \
            -I$(COMMON_DIR)/inc/tlibc \
            -I$(COMMON_DIR)/inc/stdc++ \
            -I$(COMMON_DIR)/inc/internal \

CPPFLAGS += -I$(LINUX_SDK_DIR)/trts       \
            -I$(LINUX_SDK_DIR)/trts/linux

ifeq ($(BUILD),ANDROID)
CPPFLAGS += -I$(ROOT_DIR)/android/ndk-toolchain/sysroot/usr/include
endif   #ANDROID

CPP_SRCS := $(wildcard src/*.cpp)
CPP_OBJS := $(sort $(addprefix $(OBJDIR)/, $(notdir $(CPP_SRCS:.cpp=.o))))

OBJS     := $(CPP_OBJS)

LIBCXX_NAME = $(BUILD_DIR)/libcxx.a

.PHONY:all
all: $(LIBCXX_NAME)

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

$(LIBCXX_NAME): $(OBJS) | $(BUILD_DIR)
	$(call SAY,AR,=>,$(LIBCXX_NAME))
	$(Q)$(AR) rcs $(LIBCXX_NAME) $^

$(OBJDIR)/%.o: src/%.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(CPPFLAGS) -c $< -o $@

.PHONY: clean
clean:
	$(Q)$(RM) $(LIBCXX_NAME)
	$(Q)$(RM) -r $(OBJDIR)
