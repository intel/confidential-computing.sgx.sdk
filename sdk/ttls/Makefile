#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

TOP_DIR  = ../..
include $(TOP_DIR)/buildenv.mk

OBJDIR := $(BUILD_DIR)/obj/ttls

TLSNAME = sgx_ttls
EDLFILE = $(TOP_DIR)/common/inc/$(TLSNAME).edl

PREBUILT_OPENSSL_PATH ?= $(ROOT_DIR)/prebuilt/dcap/openssl
CBOR_PATH = $(LINUX_EXTERNAL_DIR)/cbor
CBOR_RELATIVE_PATH = ../../external/cbor
# Same name as external/cbor/Makefile's CBOR_ROOT so a command-line override
# reaches both trees, not just the one make recurses into.
CBOR_ROOT = $(CBOR_PATH)/build
CBOR_OUT = $(CBOR_ROOT)/$(BUILD_VARIANT)

INCLUDE += -I$(COMMON_DIR)/inc/tlibc                                    \
           -I$(COMMON_DIR)/inc/internal                                 \
           -I$(LINUX_SDK_DIR)/include/ra_tls/forward_decls              \
           -I$(COMMON_DIR)/inc                                          \
           -I$(LINUX_SDK_DIR)/tlibcxx/include                           \
           -I$(LINUX_SDK_DIR)/tvl                                       \
           -include./tsgxsslio.h                                        \
           -I$(PREBUILT_OPENSSL_PATH)/inc

INCLUDE_TDX := $(filter-out -I$(PREBUILT_OPENSSL_PATH)/inc,$(INCLUDE))

INCLUDE += -I$(CBOR_OUT)/trusted/include
INCLUDE += -I$(OBJDIR)

INCLUDE_TDX += -I$(CBOR_OUT)/untrusted/include
INCLUDE_TDX += -I$(OBJDIR)

CXXFLAGS_TDX := $(CXXFLAGS) $(COMMON_LDFLAGS) -fPIC $(WERROR_FLAG) -Wno-unused-parameter
CXXFLAGS += $(ENCLAVE_CXXFLAGS) $(WERROR_FLAG)

EDGER8R_DIR    := $(LINUX_SDK_DIR)/edger8r/linux
EDGER8R        := $(EDGER8R_DIR)/_build/Edger8r.native

SRC := $(wildcard *.cpp)

OBJ := $(addprefix $(OBJDIR)/, $(sort $(SRC:.cpp=.o)))
OBJ_TDX := $(addprefix $(OBJDIR)/tdx_, $(sort $(SRC:.cpp=.o)))
TLS_HEADER := $(OBJDIR)/$(TLSNAME)_t.h

TRUSTED_CBOR_LIB = libsgx_cbor.a
UNTRUSTED_CBOR_LIB = libcbor.a
TRUSTED_CBOR_LIB_DIR = $(CBOR_OUT)/trusted/lib
UNTRUSTED_CBOR_LIB_DIR = $(CBOR_OUT)/untrusted/lib

LIBNAME := $(BUILD_DIR)/libsgx_ttls.a
LIBNAME_TDX := $(BUILD_DIR)/libtdx_tls.a

$(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: all cbor_trusted cbor_untrusted PREPARE_SGX_SSL
all: $(LIBNAME) $(LIBNAME_TDX)

$(TLS_HEADER): $(EDLFILE) $(EDGER8R) | $(OBJDIR)
	$(call SAY,GEN,=>,$@)
	$(Q)cd $(OBJDIR) && $(EDGER8R) --trusted --header-only --search-path $(abspath $(TOP_DIR)/common/inc) $(abspath $(EDLFILE))

$(EDGER8R):
	$(MAKE) -C $(EDGER8R_DIR)

# cbor owns freshness: a no-op when current, and it locks any rebuild.
cbor_trusted cbor_untrusted:
	$(MAKE) -C $(CBOR_RELATIVE_PATH) $@

$(LIBNAME): $(OBJ) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rs $@ $(OBJ)
	$(Q)$(MKDIR) $(BUILD_DIR)/.libsgx_cbor
	$(Q)$(RM) $(BUILD_DIR)/.libsgx_cbor/* && cd $(BUILD_DIR)/.libsgx_cbor && $(AR) x $(TRUSTED_CBOR_LIB_DIR)/$(TRUSTED_CBOR_LIB)
	$(Q)$(AR) rs $@ $(BUILD_DIR)/.libsgx_cbor/*.o
	$(Q)$(RM) -r $(BUILD_DIR)/.libsgx_cbor

$(LIBNAME_TDX): $(OBJ_TDX) | $(BUILD_DIR)
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rs $@ $(OBJ_TDX)
	$(Q)$(MKDIR) $(BUILD_DIR)/.tdx_cbor
	$(Q)$(RM) $(BUILD_DIR)/.tdx_cbor/* && cd $(BUILD_DIR)/.tdx_cbor && $(AR) x $(UNTRUSTED_CBOR_LIB_DIR)/$(UNTRUSTED_CBOR_LIB)
	$(Q)$(AR) rs $@ $(BUILD_DIR)/.tdx_cbor/*.o
	$(Q)$(RM) -r $(BUILD_DIR)/.tdx_cbor

# ttls.cpp includes sgx_ttls_t.h unconditionally, so the TDX objects need the
# generated header too -- without this a parallel build can compile them first.
$(OBJ) $(OBJ_TDX): $(TLS_HEADER)

$(OBJ): cbor_trusted
$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(INCLUDE)  -c $< -o $@

$(OBJ_TDX): cbor_untrusted
$(OBJDIR)/tdx_%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS_TDX) $(INCLUDE_TDX) -DTDX_ENV -c $< -o $@

.PHONY: clean
clean:
	$(Q)$(RM) -r $(OBJDIR)
	$(Q)$(RM) *_t.* *_u.*
	$(Q)$(RM) $(LIBNAME) $(LIBNAME_TDX)
	$(MAKE) -C $(EDGER8R_DIR) clean
	$(MAKE) -C $(CBOR_PATH) clean

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all
