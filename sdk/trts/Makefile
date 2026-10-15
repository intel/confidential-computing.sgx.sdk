#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

# Per-variant object directory (BUILD_DIR is set per-variant in buildenv.mk)
# Passed to linux/Makefile explicitly below rather than exported, so the child
# takes it as a command-line value and ignores any stray OBJDIR in the environment.
OBJDIR := $(BUILD_DIR)/obj/trts

CPPFLAGS += -I$(COMMON_DIR)/inc          \
            -I$(COMMON_DIR)/inc/internal \
            -I$(COMMON_DIR)/inc/tlibc    \
            -I$(LINUX_SDK_DIR)/tlibcxx/include \
            -I$(LINUX_SDK_DIR)/pthread   \
            -I$(SGX_EMM_INC_DIR)

# Trusted code: the enclave flag sets from buildenv.mk extend the base ones here.
CXXFLAGS += $(ENCLAVE_CXXFLAGS) \
            $(WERROR_FLAG) \
            -fno-exceptions \
            -fno-rtti

CFLAGS   += $(ENCLAVE_CFLAGS) \
            $(WERROR_FLAG)

# trts_nsp.cpp initialises the stack guard, so it builds without the stack protector.
TCXXFLAGS := $(patsubst -fstack-protector%,-fno-stack-protector,$(CXXFLAGS))

OBJS1 := init_enclave.o  \
        trts.o           \
        trts_ecall.o     \
        trts_ocall.o     \
        ema_init.o     \
        trts_util.o      \
        trts_veh.o       \
        trts_xsave.o     \
        init_optimized_lib.o \
        trts_version.o \
        trts_add_trim.o

OBJS2 := trts_nsp.o

OBJS3 := ctd.o # The CTD requires AVX2

OBJS := $(addprefix $(OBJDIR)/, $(OBJS1) $(OBJS2) $(OBJS3))
# linux/Makefile archives these but must never rebuild them -- only the rules
# below apply the objcopy section-flag pass.
TRTS_OBJS := $(OBJS)
export TRTS_OBJS

all: $(OBJS) elf_parser

$(addprefix $(OBJDIR)/, $(OBJS1)): $(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(CPPFLAGS) -fPIC $< -o $@
	$(Q)objcopy $@ --set-section-flags .niprod='alloc','readonly'

$(addprefix $(OBJDIR)/, $(OBJS2)): $(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(TCXXFLAGS) $(CPPFLAGS) -fPIC $< -o $@

$(addprefix $(OBJDIR)/, $(OBJS3)): $(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -mavx2 -O3 -masm=intel $(filter-out -O2,$(CFLAGS)) \
		-fPIC $(CPPFLAGS) -c $< -o $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

.PHONY: elf_parser
elf_parser: $(OBJS)
	$(MAKE) -C linux OBJDIR=$(OBJDIR)

.PHONY: clean
clean:
	$(Q)$(RM) -r $(OBJDIR) *.bak *~
	$(MAKE) -C linux clean OBJDIR=$(OBJDIR)
