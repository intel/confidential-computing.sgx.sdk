#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#


include ../../../buildenv.mk

SIM_DIR  := $(CUR_DIR)/..

CPPFLAGS += $(ADDED_INC) # for unbuntu 11 and later version
CPPFLAGS += -I$(COMMON_DIR)/inc/           \
            -I$(COMMON_DIR)/inc/internal   \
            -I$(COMMON_DIR)/inc/tlibc      \
            -I$(SIM_DIR)/assembly/         \
            -I$(SIM_DIR)/assembly/linux    \
            -I$(SIM_DIR)/uinst/            \
            -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux  \
            -I$(LINUX_SDK_DIR)/selib

CXXFLAGS += $(ENCLAVE_CXXFLAGS) $(WERROR_FLAG) -fno-exceptions -fno-rtti

OBJDIR := $(BUILD_DIR)/obj/sim_tinst

LIBSESIMU_T := $(OBJDIR)/libsesimu_t.a

OBJS := $(addprefix $(OBJDIR)/, deriv.o t_instructions.o)

.PHONY:all
all: $(LIBSESIMU_T)

$(LIBSESIMU_T): $(OBJS)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rcs $@ $^

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(CPPFLAGS) $< -o $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	$(Q)$(RM) *.o libsesimu_t.a $(OBJS) $(LIBSESIMU_T)
