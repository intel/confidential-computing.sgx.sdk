#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

TOP_DIR = ../../../..
include $(TOP_DIR)/buildenv.mk

get_version_name = $(addsuffix _VERSION,$(shell echo $(subst _deploy,,$(subst libsgx_,,$(basename $1))) | tr a-z A-Z))

PREBUILT_OPENSSL_DIR := $(ROOT_DIR)/prebuilt/dcap/openssl
CRYPTO_LIB := -L$(PREBUILT_OPENSSL_DIR)/lib/linux64 -lcrypto

INCLUDES := -I..                                                   \
            -I$(COMMON_DIR)/inc                                    \
            -I$(COMMON_DIR)/inc/internal                           \
            -I$(LINUX_SDK_DIR)/tseal                               \
            -I$(LINUX_SDK_DIR)/simulation/tinst                    \
            -I$(LINUX_SDK_DIR)/simulation/urtssim                  \
            -I$(LINUX_EXTERNAL_DIR)/rdrand/                        \
            -I$(PREBUILT_OPENSSL_DIR)/inc


CXXFLAGS += -Wall -fPIC $(INCLUDES) $(WERROR_FLAG) $(CET_FLAGS)
CFLAGS := $(filter-out -fPIC -Werror, $(CFLAGS)) -Wall $(INCLUDES) $(CET_FLAGS)


RDRAND_LIBDIR := $(LINUX_EXTERNAL_DIR)/rdrand/src
RDRAND_MAKEFILE := $(RDRAND_LIBDIR)/Makefile

EXTERNAL_LIB += -L$(RDRAND_LIBDIR) -lrdrand
EXTERNAL_LIB += -L$(RDRAND_LIBDIR) -lrt
EXTERNAL_LIB += -ldl $(CRYPTO_LIB)

vpath %.cpp . .. $(LINUX_SDK_DIR)/simulation/urtssim \
            $(COMMON_DIR)/src

vpath %.c   . $(COMMON_DIR)/src

# .so links here: its recipe derives the .lds name from $@.
OBJDIR := $(BUILD_DIR)/obj/sim_uae_service

CPP_SRC := $(wildcard *.cpp ../*.cpp) cpusvn_util.cpp sgx_read_rand.cpp
CPP_SRC += crypto_evp_digest.cpp crypto_cmac_128.cpp
C_SRC   := se_trace.c se_thread.c

# Sort before flattening: the original paths ('../x.o') order differently than
# their basenames, and that order is the link order.
OBJ := $(addprefix $(OBJDIR)/, $(notdir $(sort $(CPP_SRC:.cpp=.o)))) \
       $(addprefix $(OBJDIR)/, $(C_SRC:.c=.o))

# Linked per variant, like the objects: a single source-tree .so would look up to
# date to the next pass and be published as that variant's binary.
LIBNAME = $(addprefix $(BUILD_DIR)/, libsgx_quote_ex_sim.so libsgx_uae_service_sim.so)
LIBUAE_SERVICE_DEPLOY := $(LIBNAME:_sim.so=_deploy.so)

# Name-only view of the target: version scripts and sonames must not inherit $(BUILD_DIR).
TARGET_NAME = $(notdir $@)

.PHONY: all
all: $(LIBNAME) $(LIBUAE_SERVICE_DEPLOY) $(LEGACY_LIBUAE_SERVICE_DEPLOY)

.PHONY: unittests test
unittests:
	+$(MAKE) -C test all

test:
	+$(MAKE) -C test test

# buildenv.mk folds CET_LDFLAGS into COMMON_LDFLAGS only when MITIGATION_RET is
# not 1, so CET stays listed here to reach the mitigation flavors too.
$(BUILD_DIR)/libsgx_%_sim.so: $(OBJ) -lrdrand | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CXX) $(CXXFLAGS) $^ -shared $(CET_LDFLAGS) $(COMMON_LDFLAGS) -Wl,--version-script=$(TARGET_NAME:_sim.so=.lds) -Wl,--gc-sections $(EXTERNAL_LIB) -o $@

# One-off suppress of deprecated API warnings (token-based launch control is deprecated but we want to leave behind hollow symbols for ABI compat)
$(OBJDIR)/licensing_sim.o: ../licensing_sim.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(CPPFLAGS) -Wno-deprecated -c $< -o $@

$(OBJDIR)/quoting_sim.o: CXXFLAGS += -Wno-deprecated-declarations

$(OBJDIR)/%.o: %.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) $(CFLAGS) $(WERROR_FLAG) -fPIC -c $< -o $@

$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(CPPFLAGS) -c $< -o $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

-lrdrand: $(RDRAND_MAKEFILE)
	$(MAKE) -C $(RDRAND_LIBDIR)


$(RDRAND_MAKEFILE):
ifeq ($(ARCH), x86)
	$(call SAY,GEN,=>,$@)
	$(Q)cd $(RDRAND_LIBDIR);./configure
else
	$(call SAY,GEN,=>,$@)
	$(Q)cd $(RDRAND_LIBDIR);./configure CFLAGS=-fPIC
endif

$(BUILD_DIR)/libsgx_%_deploy.so: ../libsgx_%_deploy.c | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CC) -I$(COMMON_DIR)/inc $(CET_FLAGS) $(CET_LDFLAGS) $(COMMON_LDFLAGS) -fPIC -shared -Wl,-soname=$(TARGET_NAME:_deploy.so=.so.$(call get_major_version,$(call get_version_name,$(TARGET_NAME)))) $< -o $@

$(BUILD_DIR)/libsgx_uae_service_deploy.so: $(wildcard ../*_deploy.c) | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CC) -I$(COMMON_DIR)/inc $(CET_FLAGS) $(CET_LDFLAGS) $(COMMON_LDFLAGS) -fPIC -shared -Wl,-soname=$(TARGET_NAME:_deploy.so=.so) $^ -o $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean:
	+$(MAKE) -C test clean
	$(Q)$(RM) *.o
	$(Q)$(RM) ../*.o *.orig
	$(Q)$(RM) $(LIBNAME)
	$(Q)$(RM) $(LIBUAE_SERVICE_DEPLOY)
	$(Q)$(RM) -r $(OBJDIR)
ifeq ($(RDRAND_MAKEFILE), $(wildcard $(RDRAND_MAKEFILE)))
	$(Q)$(MAKE) distclean -C $(RDRAND_LIBDIR)
endif

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all

# Last, not first: its `coverage` target would otherwise become the default
# goal ahead of `all`.
include $(ROOT_DIR)/coverage-report.mk
