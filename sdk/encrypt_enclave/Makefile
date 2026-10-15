#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

INC_DIR	:= -I$(COMMON_DIR)/inc -I$(COMMON_DIR)/inc/internal -I.
CXXFLAGS += $(INC_DIR) -Wno-attributes -mrdrnd -fpie -Werror=format-security
LDFLAGS := -pie $(COMMON_LDFLAGS)

OBJDIR := $(BUILD_DIR)/obj/encrypt_enclave

LINK_FLAGS := -lcrypto -L$(BUILD_DIR) -lsgx_tservice
CPP_FILES := encryptip.cpp
OBJS := $(addprefix $(OBJDIR)/, $(CPP_FILES:.cpp=.o))
TOOL_NAME := sgx_encrypt

.PHONY: all

all: $(BUILD_DIR)/$(TOOL_NAME)

$(BUILD_DIR) $(OBJDIR):
	$(Q)$(MKDIR) $@

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $< -o $@ $(CXXFLAGS)

$(BUILD_DIR)/$(TOOL_NAME): $(OBJS) | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CXX) $^ -o $@ $(LINK_FLAGS) $(LDFLAGS)

.PHONY: clean
clean:
	$(Q)$(RM) $(TOOL_NAME) $(CPP_FILES:.cpp=.o) $(OBJS) $(BUILD_DIR)/$(TOOL_NAME)

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all

