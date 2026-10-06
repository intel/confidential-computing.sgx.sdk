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
LIBCBOR_PATH := $(CBOR_OUT)/untrusted/lib
CBOR_INCLUDE := $(CBOR_OUT)/untrusted/include

INCLUDE += -I.
INCLUDE += -I$(COMMON_DIR)                                              \
           -I$(COMMON_DIR)/inc                                          \
           -I$(COMMON_DIR)/inc/internal                                 \
           -I$(LINUX_SDK_DIR)/include/ra_tls/forward_decls              \
           -I$(PREBUILD_OPENSSL_PATH)/inc                               \
           -I$(CBOR_OUT)/untrusted/include                              \
           -I$(CERT_UTIL_DIR)


CXXFLAGS += $(COMMON_LDFLAGS) -fPIC -Werror -Wno-unused-parameter


vpath %.cpp .. $(COMMON_DIR)/src $(CERT_UTIL_DIR)

SRC :=  utls.cpp

LIBCBOR := libcbor.a

HOST_CERT_SRC := $(CERT_UTIL_DIR)/cert_verifier.cpp

OBJ := $(addprefix $(OBJDIR)/, $(SRC:.cpp=.o))

# Shared with ../ttls, which builds it for the enclave; keep the host-flag
# object here so neither build can overwrite the other's.
CERT_OBJ := $(addprefix $(OBJDIR)/, $(notdir $(HOST_CERT_SRC:.cpp=.o)))

LIBNAME  = $(BUILD_DIR)/libsgx_utls.a

CBOR_HEADER := cbor.h

$(OBJDIR):
	@$(MKDIR) $@

$(BUILD_DIR):
	@$(MKDIR) $@

.PHONY: all cbor_untrusted
all: $(LIBNAME)

$(LIBNAME): $(OBJ) $(CERT_OBJ) | $(BUILD_DIR)
	$(AR) rs $@ $(OBJ) $(CERT_OBJ)
	$(MKDIR) $(BUILD_DIR)/.libcbor
	$(RM) $(BUILD_DIR)/.libcbor/* && cd $(BUILD_DIR)/.libcbor && $(AR) x $(LIBCBOR_PATH)/$(LIBCBOR)
	$(AR) rs $@ $(BUILD_DIR)/.libcbor/*.o
	@$(RM) -r $(BUILD_DIR)/.libcbor

$(OBJDIR)/%.o: %.cpp cbor_untrusted | $(OBJDIR)
	$(CXX) $(CXXFLAGS) -Wno-deprecated-declarations $(INCLUDE) -c $< -o $@

$(OBJDIR)/%.o: $(CERT_UTIL_DIR)/%.cpp cbor_untrusted | $(OBJDIR)
	$(CXX) $(CXXFLAGS) -Wno-deprecated-declarations $(INCLUDE) -c $< -o $@

$(HOST_CERT_SRC): cbor_untrusted

cbor_untrusted: 
	# before build utls, check cbor untrusted  
	@if [ ! -f $(CBOR_INCLUDE)/$(CBOR_HEADER) ] || [ ! -f $(LIBCBOR_PATH)/$(LIBCBOR) ]; then \
		$(MAKE) -C $(CBOR_PATH) cbor_untrusted; \
	fi

.PHONY: clean
clean:
	@$(RM) -r $(OBJDIR)
	@$(RM) $(LIBNAME)
	$(MAKE) -C $(CBOR_PATH) clean

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all
