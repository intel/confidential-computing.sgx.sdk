#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

TOP_DIR  = ../..
include $(TOP_DIR)/buildenv.mk

OBJDIR := $(BUILD_DIR)/obj/utls

CERT_UTIL_DIR   := ../ttls
PREBUILD_OPENSSL_PATH ?= $(ROOT_DIR)/prebuilt/dcap/openssl
CBOR_PATH = $(LINUX_EXTERNAL_DIR)/cbor
# Same name as external/cbor/Makefile's CBOR_ROOT so a command-line override
# reaches both trees, not just the one make recurses into.
CBOR_ROOT = $(CBOR_PATH)/build
CBOR_OUT = $(CBOR_ROOT)/$(BUILD_VARIANT)
UNTRUSTED_CBOR_LIB_DIR := $(CBOR_OUT)/untrusted/lib

INCLUDE += -I.
INCLUDE += -I$(COMMON_DIR)                                              \
           -I$(COMMON_DIR)/inc                                          \
           -I$(COMMON_DIR)/inc/internal                                 \
           -I$(LINUX_SDK_DIR)/include/ra_tls/forward_decls              \
           -I$(PREBUILD_OPENSSL_PATH)/inc                               \
           -I$(CBOR_OUT)/untrusted/include                              \
           -I$(CERT_UTIL_DIR)


CXXFLAGS += $(COMMON_LDFLAGS) -fPIC $(WERROR_FLAG) -Wno-unused-parameter


vpath %.cpp .. $(COMMON_DIR)/src $(CERT_UTIL_DIR)

SRC :=  utls.cpp

UNTRUSTED_CBOR_LIB := libcbor.a

HOST_CERT_SRC := $(CERT_UTIL_DIR)/cert_verifier.cpp

OBJ := $(addprefix $(OBJDIR)/, $(SRC:.cpp=.o))

# Shared with ../ttls, which builds it for the enclave; keep the host-flag
# object here so neither build can overwrite the other's.
CERT_OBJ := $(addprefix $(OBJDIR)/, $(notdir $(HOST_CERT_SRC:.cpp=.o)))

LIBNAME  = $(BUILD_DIR)/libsgx_utls.a

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: all cbor_untrusted
all: $(LIBNAME)

$(LIBNAME): $(OBJ) $(CERT_OBJ) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rs $@ $(OBJ) $(CERT_OBJ)
	$(Q)$(MKDIR) $(BUILD_DIR)/.libcbor
	$(Q)$(RM) $(BUILD_DIR)/.libcbor/* && cd $(BUILD_DIR)/.libcbor && $(AR) x $(UNTRUSTED_CBOR_LIB_DIR)/$(UNTRUSTED_CBOR_LIB)
	$(Q)$(AR) rs $@ $(BUILD_DIR)/.libcbor/*.o
	$(Q)$(RM) -r $(BUILD_DIR)/.libcbor

$(OBJDIR)/%.o: %.cpp cbor_untrusted | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) -Wno-deprecated-declarations $(INCLUDE) -c $< -o $@

$(OBJDIR)/%.o: $(CERT_UTIL_DIR)/%.cpp cbor_untrusted | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) -Wno-deprecated-declarations $(INCLUDE) -c $< -o $@

$(HOST_CERT_SRC): cbor_untrusted

# cbor owns freshness: a no-op when current, and it locks any rebuild.
cbor_untrusted:
	$(MAKE) -C $(CBOR_PATH) $@

.PHONY: clean
clean:
	$(Q)$(RM) -r $(OBJDIR)
	$(Q)$(RM) $(LIBNAME)
	$(MAKE) -C $(CBOR_PATH) clean

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all
