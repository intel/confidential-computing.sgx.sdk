#
# Copyright(c) 2011-2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

EMM_DIR = emm_src
# Build variant-specific objects/archives under build_<variant> to prevent
# mitigation cross-contamination when passes run without an intervening clean.
EMM_BUILD = build_$(BUILD_VARIANT)
OBJDIR = $(EMM_BUILD)/obj

CPPFLAGS += -I$(EMM_DIR)/include      \
            -I$(COMMON_DIR)/inc/tlibc \
            -Wno-missing-braces       \
            -Wno-unused-parameter

C_Files := $(EMM_DIR)/bit_array.c   \
           $(EMM_DIR)/ema.c         \
           $(EMM_DIR)/emalloc.c     \
           $(EMM_DIR)/emm_private.c \
           $(EMM_DIR)/sgx_mm.c

OBJS := $(addprefix $(OBJDIR)/, $(notdir $(C_Files:.c=.o)))
OBJS := $(sort $(OBJS))

LIB_NAME := $(EMM_BUILD)/libsgx_mm.a
# Keep the consumed filename/path shape for sdk/trts packaging, but it still
# lands in a variant-specific BUILD_DIR (build/linux, build/linuxLOAD, ...).
LIB_STAGED := $(BUILD_DIR)/libsgx_mm.a

vpath %.c $(EMM_DIR)

CHECK_SOURCE :=
ifeq ("$(wildcard $(EMM_DIR)/sgx_mm.c)", "")
CHECK_SOURCE := emm_code
endif

.PHONY: all clean emm_code preparation

all: $(LIB_NAME) | $(BUILD_DIR)
	$(Q)$(CP) $(LIB_NAME) $(LIB_STAGED)

# Fetch the source if missing (honors OFFLINE_BUILD); called by the top-level preparation targets.
preparation: $(CHECK_SOURCE)
	@:

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(EMM_BUILD):
	$(Q)$(MKDIR) $@

$(LIB_NAME): $(CHECK_SOURCE) $(OBJS) | $(EMM_BUILD)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rcs $@ $(OBJS)

$(OBJS): $(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) -c $(COMMON_FLAGS) $(ENCLAVE_CFLAGS) $(CPPFLAGS) $< -o $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

emm_code:
ifeq ($(OFFLINE_BUILD),1)
	@echo "ERROR: OFFLINE_BUILD=1 but external/sgx-emm/$(EMM_DIR) is missing, and fetching it needs network access."; \
	echo "       Provide the sgx-emm source there out-of-band, or run the top-level"; \
	echo "       'make preparation' with OFFLINE_BUILD=0 to fetch it automatically."; \
	exit 1
else ifeq ($(shell git rev-parse --is-inside-work-tree 2> /dev/null), true)
	git submodule update -f --init --recursive -- $(EMM_DIR)
else
	$(Q)$(RM) -rf $(EMM_DIR)
	git clone -b sgx-emm-1.0.3 https://github.com/intel/sgx-emm.git --depth 1 $(EMM_DIR)
endif

.PHONY: clean_legacy
# One-off: the pre-per-variant build compiled in-source and archived here. Paths
# are literal, never variables, so an overridden build dir cannot widen the delete.
clean_legacy:
	$(Q)$(RM) emm_src/*.o libsgx_mm.a

clean: clean_legacy
	$(Q)$(RM) -r $(addprefix build_,$(SGX_BUILD_VARIANTS)) $(LIB_STAGED) *.bak *~

