#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

TVL_CPP_SRCS := $(wildcard *.cpp)
TVL_OBJS := $(TVL_CPP_SRCS:.cpp=.o)

COMMON_INCLUDE	:= -I$(COMMON_DIR)/inc -I$(COMMON_DIR)/inc/tlibc -I$(LINUX_SDK_DIR)/tlibcxx/include
TVL_INC  += $(COMMON_INCLUDE)


TVL_LIB  := sgx_dcap_tvl
TVL_NAME := lib$(TVL_LIB).a

# Per-module object directory for proper incremental builds
# (BUILD_DIR is set per-variant in buildenv.mk)
OBJDIR := $(BUILD_DIR)/obj/tvl
TVL_OBJS_FULL := $(addprefix $(OBJDIR)/, $(TVL_OBJS))

ifneq ($(DEBUG), 1)
    COMMON_FLAGS += -ffunction-sections -fdata-sections
endif

ENCLAVE_CXXFLAGS += $(SGX_COMMON_CXXFLAGS) $(COMMON_FLAGS) -fPIC

.PHONY: all

all: $(BUILD_DIR)/$(TVL_NAME)

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(ENCLAVE_CXXFLAGS) $(TVL_INC) -c $< -o $@

$(BUILD_DIR)/$(TVL_NAME): $(TVL_OBJS_FULL) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rsD $@ $^


.PHONY: clean

clean:
	@echo "Cleaning objects"
	$(Q)rm -rf $(OBJDIR)
	$(Q)rm -f $(BUILD_DIR)/$(TVL_NAME)
