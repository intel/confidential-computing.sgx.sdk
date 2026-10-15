#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../../buildenv.mk

OBJDIR := $(BUILD_DIR)/obj/tswitchless

# SL = Switch-Less
SL_DIR := $(LINUX_SDK_DIR)/switchless
SL_DIR_COMMON := $(SL_DIR)/common
SL_DIR_SRCS := $(SL_DIR)/sgx_tswitchless

vpath %_common.c $(SL_DIR_COMMON)

EDGER8R_DIR = $(LINUX_SDK_DIR)/edger8r/linux
EDGER8R = $(EDGER8R_DIR)/_build/Edger8r.native


# Files that do NOT match *_untrusted.c or *_untrusted.S are trusted components
C_SRCS := $(wildcard $(SL_DIR_SRCS)/*.c)
C_OBJS := $(addprefix $(OBJDIR)/, $(notdir $(C_SRCS:.c=.o)))

vpath %.c $(SL_DIR_SRCS) $(SL_DIR_COMMON)

ALL_OBJS := $(C_OBJS)

# Compiler flags
SL_CFLAGS := $(CFLAGS)
SL_CFLAGS += $(ENCLAVE_CFLAGS)
SL_CFLAGS += -DSL_INSIDE_ENCLAVE
SL_CFLAGS += -std=c11
SL_CFLAGS += $(WERROR_FLAG) -Wno-redundant-decls
SL_CFLAGS += -I$(COMMON_DIR)/inc \
             -I$(COMMON_DIR)/inc/internal \
             -I$(COMMON_DIR)/inc/tlibc \
             -I$(LINUX_SDK_DIR)/trts \
             -I$(SL_DIR)/inc

SL_CXXFLAGS := $(CXXFLAGS)
SL_CXXFLAGS += $(ENCLAVE_CXXFLAGS)
SL_CXXFLAGS += -DSL_INSIDE_ENCLAVE
SL_CXXFLAGS += -I$(COMMON_DIR)/inc \
               -I$(COMMON_DIR)/inc/internal \
               -I$(COMMON_DIR)/inc/tlibc \
               -I$(LINUX_SDK_DIR)/trts \
               -I$(SL_DIR)/inc

ifdef DEBUG
	SL_CFLAGS += -DSL_DEBUG
	SL_CXXFLAGS += -DSL_DEBUG
endif


# Primary build targets
OUT_LIB := $(BUILD_DIR)/libsgx_tswitchless.a

GREEN :=\033[1;32m
NC :=\033[0m

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: all build_src clean
all: build_src

build_src: $(OUT_LIB)

$(OUT_LIB): $(ALL_OBJS) | $(BUILD_DIR)
	$(Q)$(AR) rcs $@ $^
	@echo "$(GREEN)LINK => $@$(NC)"

$(OBJDIR)/%.o: %.c sgx_tswitchless_t.h | $(OBJDIR)
	$(Q)$(CXX) $(SL_CXXFLAGS) -c $< -o $@
	@echo "$(CXX) <= $@"


sgx_tswitchless_t.h: $(EDGER8R)
	$(EDGER8R) --header-only --trusted $(COMMON_DIR)/inc/sgx_tswitchless.edl --search-path $(COMMON_DIR)/inc

$(EDGER8R):
	$(MAKE) -C $(EDGER8R_DIR)


clean:
	$(Q)$(RM) $(OUT_LIB) sgx_tswitchless_t.h
	$(Q)$(RM) -r $(OBJDIR)


