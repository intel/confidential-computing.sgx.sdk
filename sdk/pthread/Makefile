#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

TOP_DIR = ../..
include ../../buildenv.mk

# Per-variant object directory (BUILD_DIR is set per-variant in buildenv.mk)
OBJDIR := $(BUILD_DIR)/obj/pthread

CXXFLAGS += $(ENCLAVE_CXXFLAGS) $(WERROR_FLAG) -fno-exceptions -fno-rtti

#libsgx_pthread.a must be built with -fpic option, or pthread will crash in SIM mode
CXXFLAGS := $(subst -fpie,, $(CXXFLAGS))
CXXFLAGS += -fpic

CPPFLAGS := -I$(COMMON_DIR)/inc/internal \
            -I$(COMMON_DIR)/inc          \
            -I$(COMMON_DIR)/inc/tlibc    \
            -I$(COMMON_DIR)/../sdk/trts

OBJ_NAMES := pthread.o \
             pthread_once.o \
             pthread_mutex.o \
             pthread_cond.o \
             pthread_tls.o \
             pthread_rwlock.o

OBJ := $(addprefix $(OBJDIR)/, $(OBJ_NAMES))

EDGER8R_DIR = $(LINUX_SDK_DIR)/edger8r/linux
EDGER8R = $(EDGER8R_DIR)/_build/Edger8r.native
LIBPTHREAD := $(BUILD_DIR)/libsgx_pthread.a

.PHONY:all
all: $(LIBPTHREAD)

$(OBJDIR)/pthread.o: $(COMMON_DIR)/inc/sgx_pthread_t.h

$(COMMON_DIR)/inc/sgx_pthread_t.h: $(COMMON_DIR)/inc/sgx_pthread.edl $(EDGER8R)
	$(call SAY,GEN,=>,$@)
	$(Q)$(EDGER8R) --header-only --trusted --search-path $(TOP_DIR)/common/inc sgx_pthread.edl

$(EDGER8R):
	$(MAKE) -C $(EDGER8R_DIR)

$(LIBPTHREAD): $(OBJ) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rcs $@ $^

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(CPPFLAGS) $< -o $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	$(Q)$(RM) -r $(OBJDIR) $(LIBPTHREAD)
	$(Q)$(RM) sgx_pthread_t.*
	$(MAKE) -C $(EDGER8R_DIR) clean

.PHONY: rebuild
rebuild: 
	$(MAKE) clean
	$(MAKE) all
