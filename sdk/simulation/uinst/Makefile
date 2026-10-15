#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../../buildenv.mk

SIM_DIR := $(CUR_DIR)/..

ifndef DEBUG
CXXFLAGS += -DDISABLE_TRACE
CFLAGS += -DDISABLE_TRACE
endif

CPPFLAGS += $(ADDED_INC)
CPPFLAGS += -I$(COMMON_DIR)/inc/         \
            -I$(COMMON_DIR)/inc/internal \
            -I$(SIM_DIR)/assembly/       \
            -I$(SIM_DIR)/assembly/linux  \
            -I$(SIM_DIR)/tinst/          \
            -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts      \
            -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux

CXXFLAGS += $(WERROR_FLAG) -fPIC $(CET_FLAGS)

OBJDIR := $(BUILD_DIR)/obj/sim_uinst

OBJ1 := $(addprefix $(OBJDIR)/linux/, set_tls.o restore_tls.o get_tcs.o)

LIBSESIMU_U := $(OBJDIR)/libsesimu_u.a

.PHONY:all
all: $(LIBSESIMU_U)

$(OBJDIR)/enclave_mngr.o: enclave_mngr.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(CPPFLAGS) -c $< -o $@

# Explicitly disable optimization for 'u_instructions.cpp',
# since the '_SE3' function has assumptions on stack layout.
#
$(OBJDIR)/u_instructions.o: u_instructions.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(CPPFLAGS) -O0 -Wno-error=cpp -c $< -o $@

$(LIBSESIMU_U): $(OBJDIR)/u_instructions.o $(OBJDIR)/enclave_mngr.o $(OBJ1)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rcs $@ $^

# make runs a multi-target rule's recipe once per target; keeping the recursion on
# a single phony target builds linux/ once, not once per object.
.PHONY: linux-objs
linux-objs:
	$(MAKE) -C linux

$(OBJ1): linux-objs

$(OBJDIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	$(MAKE) -C linux clean
	$(Q)$(RM) *.o *.a *.so
	$(Q)$(RM) -r $(OBJDIR)
