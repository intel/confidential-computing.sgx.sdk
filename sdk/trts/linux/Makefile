#
# Copyright (C) 2011-2021 Intel Corporation. All rights reserved.
#
# Redistribution and use in source and binary forms, with or without
# modification, are permitted provided that the following conditions
# are met:
#
#   * Redistributions of source code must retain the above copyright
#     notice, this list of conditions and the following disclaimer.
#   * Redistributions in binary form must reproduce the above copyright
#     notice, this list of conditions and the following disclaimer in
#     the documentation and/or other materials provided with the
#     distribution.
#   * Neither the name of Intel Corporation nor the names of its
#     contributors may be used to endorse or promote products derived
#     from this software without specific prior written permission.
#
# THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
# "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
# LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
# A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
# OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
# SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
# LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
# DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
# THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
# (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
# OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
#
#

include ../../../buildenv.mk

# Standalone-safe default; the parent (sdk/trts/Makefile) passes OBJDIR on the
# command line, which overrides this. Plain `=` so a stray OBJDIR in the
# environment cannot redirect what `clean` removes.
OBJDIR = $(BUILD_DIR)/obj/trts

CFLAGS += $(WERROR_FLAG) $(ENCLAVE_CFLAGS)          \
          -I$(LINUX_SDK_DIR)/trts            \
          -I$(COMMON_DIR)/inc                \
          -I$(COMMON_DIR)/inc/internal       \
          -I$(COMMON_DIR)/inc/internal/linux \
          -I$(LINUX_SDK_DIR)/tlibc           \
          -I$(LINUX_SDK_DIR)/simulation/assembly/ \
          -I$(SGX_EMM_INC_DIR)

CXXFLAGS += $(WERROR_FLAG) $(ENCLAVE_CXXFLAGS)      \
          -I$(LINUX_SDK_DIR)/trts            \
          -I$(COMMON_DIR)/inc                \
          -I$(COMMON_DIR)/inc/internal/      \
          -I$(SGX_EMM_INC_DIR)

TCFLAGS   += -nostdinc \
             -I$(COMMON_DIR)/inc/tlibc/

ifneq ($(MITIGATION-CVE-2020-0551), LOAD)
ifneq ($(MITIGATION-CVE-2020-0551), CF)
# Enable below flag to treat warning as error for assembly code
# It doesn't work for mitigation mode.
        TCFLAGS += -Wa,--fatal-warnings
endif
endif

LDCFLAGS  := -shared -nostdlib -nodefaultlibs -nostartfiles

OSSL_FIPS_SRC := ossl_fips.c
OSSL_FIPS_OBJ := $(OBJDIR)/$(OSSL_FIPS_SRC:.c=.o)

# Sources this directory owns. Everything else in ../ belongs to the parent
# Makefile, which compiles it into the same $(OBJDIR) with an extra objcopy pass;
# those objects arrive via $(TRTS_OBJS) and are archived here, never rebuilt --
# rebuilding them with the generic rules below would silently drop that pass.
# trts_aex.cpp and ema_rt.c are the ../ sources the parent does not build: they
# need this directory's enclave CFLAGS/TCFLAGS, so they are named explicitly
# below rather than reached through a wildcard.
CPP_SRCS  := ../trts_aex.cpp
C_SRCS    := ../ema_rt.c $(filter-out $(OSSL_FIPS_SRC), $(wildcard *.c))
ASM_SRCS  := $(wildcard *.S) \
             $(COMMON_DIR)/src/linux/xsave_gnu.S

LOCAL_OBJS := $(patsubst %.cpp,$(OBJDIR)/%.o,$(notdir $(CPP_SRCS)))
LOCAL_OBJS += $(patsubst %.c,$(OBJDIR)/%.o,$(notdir $(C_SRCS)))
LOCAL_OBJS += $(patsubst %.S,$(OBJDIR)/%.o,$(notdir $(ASM_SRCS)))

# $(error) is parse-time, so it must not fire for goals that never consume the
# list -- `clean` has to keep working standalone, for partial-build recovery.
# No goal means the default one, `all`, which does consume it.
TRTS_OBJS_CONSUMERS := $(if $(MAKECMDGOALS),$(filter-out clean,$(MAKECMDGOALS)),all)
ifeq ($(strip $(TRTS_OBJS)),)
ifneq ($(strip $(TRTS_OBJS_CONSUMERS)),)
$(error TRTS_OBJS is empty -- build via 'make -C $(LINUX_SDK_DIR)/trts', which owns the ../ objects this archive needs)
endif
endif

OBJS := $(sort $(TRTS_OBJS) $(LOCAL_OBJS))

# No `vpath %.cpp/%.c ..`: without it the generic rules cannot reach a parent
# source even by accident.
vpath %.S $(COMMON_DIR)/src/linux

LIBTRTS = $(BUILD_DIR)/libsgx_trts.a
LIBSGX_MM_PATH = $(LINUX_EXTERNAL_DIR)/sgx-emm
# Pull the mm archive from the matching variant build tree.
LIBSGX_MM = $(LIBSGX_MM_PATH)/build_$(BUILD_VARIANT)/libsgx_mm.a
LIBOSSLFIPS = $(BUILD_DIR)/libsgx_ossl_fips.a

.PHONY: all
all: $(LIBTRTS) $(LIBOSSLFIPS)

$(LIBSGX_MM):
	$(MAKE) -C $(LIBSGX_MM_PATH)

$(LIBTRTS): $(OBJS) $(LIBSGX_MM) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rsD $@ $(OBJS) 
	$(Q)$(MKDIR) $(BUILD_DIR)/.libsgx_mm
	$(Q)$(RM) $(BUILD_DIR)/.libsgx_mm/* && cd $(BUILD_DIR)/.libsgx_mm && $(AR) x $(LIBSGX_MM)
	$(Q)$(AR) rsD $@ $(BUILD_DIR)/.libsgx_mm/*.o
	$(Q)$(RM) -rf $(BUILD_DIR)/.libsgx_mm

$(LIBOSSLFIPS): $(OSSL_FIPS_OBJ) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rsD $@ $(OSSL_FIPS_OBJ)

$(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) $(CFLAGS) $(TCFLAGS) -c $< -o $@

$(OBJDIR)/trts_aex.o: ../trts_aex.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(TCFLAGS) -c $< -o $@

$(OBJDIR)/ema_rt.o: ../ema_rt.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) $(CFLAGS) $(TCFLAGS) -c $< -o $@

$(OBJDIR)/%.o: %.S | $(OBJDIR)
	$(call SAY,AS,<=,$<)
	$(Q)$(CC) $(CFLAGS) $(TCFLAGS) -c $< -o $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	$(Q)$(RM) -r $(OBJDIR) $(LIBTRTS) $(LIBOSSLFIPS)
	$(Q)$(MAKE) -C $(LIBSGX_MM_PATH) clean

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all

