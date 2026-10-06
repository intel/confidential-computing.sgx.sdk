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

ifeq ($(DEBUG), 1)
        SGXSSL_TLIB = sgx_tsgxssld
        SGXSSL_TCRYPTO = sgx_tsgxssl_cryptod
else
        SGXSSL_TLIB = sgx_tsgxssl
        SGXSSL_TCRYPTO = sgx_tsgxssl_crypto
endif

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

CXXFLAGS_TDX := $(CXXFLAGS) $(COMMON_LDFLAGS) -fPIC -Werror -Wno-unused-parameter
CXXFLAGS += $(ENCLAVE_CXXFLAGS) -Werror

EDGER8R_DIR    := $(LINUX_SDK_DIR)/edger8r/linux
EDGER8R        := $(EDGER8R_DIR)/_build/Edger8r.native

SRC := $(wildcard *.cpp)

OBJ := $(addprefix $(OBJDIR)/, $(sort $(SRC:.cpp=.o)))
OBJ_TDX := $(addprefix $(OBJDIR)/tdx_, $(sort $(SRC:.cpp=.o)))
TLS_HEADER := $(OBJDIR)/$(TLSNAME)_t.h

LIBSGX_CBOR = libsgx_cbor.a
LIBCBOR = libcbor.a
LIBSGX_CBOR_PATH = $(CBOR_OUT)/trusted/lib
LIBCBOR_PATH = $(CBOR_OUT)/untrusted/lib
CBOR_HEADER = cbor.h
SGXCBOR_INCLUDE = $(CBOR_OUT)/trusted/include
CBOR_INCLUDE = $(CBOR_OUT)/untrusted/include

LIBNAME := $(BUILD_DIR)/libsgx_ttls.a
LIBNAME_TDX := $(BUILD_DIR)/libtdx_tls.a

$(OBJDIR):
	@$(MKDIR) $@

$(BUILD_DIR):
	@$(MKDIR) $@

.PHONY: all cbor_trusted cbor_untrusted PREPARE_SGX_SSL
all: $(LIBNAME) $(LIBNAME_TDX)

$(TLS_HEADER): $(EDLFILE) $(EDGER8R) | $(OBJDIR)
	cd $(OBJDIR) && $(EDGER8R) --trusted --header-only --search-path $(abspath $(TOP_DIR)/common/inc) $(abspath $(EDLFILE))

$(EDGER8R):
	$(MAKE) -C $(EDGER8R_DIR)

# The top-level cbor_untrusted node already delegates unconditionally, once per
# build, so freshness is handled there. Guard here so that a parallel utls
# sub-make cannot re-install cbor's headers and archives underneath us.
cbor_trusted:
	@if [ ! -f $(SGXCBOR_INCLUDE)/$(CBOR_HEADER) ] || [ ! -f $(LIBSGX_CBOR_PATH)/$(LIBSGX_CBOR) ]; then \
		$(MAKE) -C $(CBOR_RELATIVE_PATH) cbor_trusted; \
	fi

cbor_untrusted:
	@if [ ! -f $(CBOR_INCLUDE)/$(CBOR_HEADER) ] || [ ! -f $(LIBCBOR_PATH)/$(LIBCBOR) ]; then \
		$(MAKE) -C $(CBOR_RELATIVE_PATH) cbor_untrusted; \
	fi

$(LIBNAME): $(OBJ) | $(BUILD_DIR)
	$(AR) rs $@ $(OBJ)
	$(MKDIR) $(BUILD_DIR)/.libsgx_cbor
	$(RM) $(BUILD_DIR)/.libsgx_cbor/* && cd $(BUILD_DIR)/.libsgx_cbor && $(AR) x $(LIBSGX_CBOR_PATH)/$(LIBSGX_CBOR)
	$(AR) rs $@ $(BUILD_DIR)/.libsgx_cbor/*.o
	@$(RM) -r $(BUILD_DIR)/.libsgx_cbor

$(LIBNAME_TDX): $(OBJ_TDX) | $(BUILD_DIR)
	$(AR) rs $@ $(OBJ_TDX)
	$(MKDIR) $(BUILD_DIR)/.tdx_cbor
	$(RM) $(BUILD_DIR)/.tdx_cbor/* && cd $(BUILD_DIR)/.tdx_cbor && $(AR) x $(LIBCBOR_PATH)/$(LIBCBOR)
	$(AR) rs $@ $(BUILD_DIR)/.tdx_cbor/*.o
	@$(RM) -r $(BUILD_DIR)/.tdx_cbor

# ttls.cpp includes sgx_ttls_t.h unconditionally, so the TDX objects need the
# generated header too -- without this a parallel build can compile them first.
$(OBJ) $(OBJ_TDX): $(TLS_HEADER)

$(OBJ): cbor_trusted
$(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(CXX) $(CXXFLAGS) $(INCLUDE)  -c $< -o $@

$(OBJ_TDX): cbor_untrusted
$(OBJDIR)/tdx_%.o: %.cpp | $(OBJDIR)
	$(CXX) $(CXXFLAGS_TDX) $(INCLUDE_TDX) -DTDX_ENV -c $< -o $@

.PHONY: clean
clean:
	@$(RM) -r $(OBJDIR)
	@$(RM) *_t.* *_u.*
	@$(RM) $(LIBNAME) $(LIBNAME_TDX)
	$(MAKE) -C $(EDGER8R_DIR) clean
	$(MAKE) -C $(CBOR_PATH) clean

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all
