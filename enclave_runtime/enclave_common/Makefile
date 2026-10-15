#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

# PSW components always use build/linux (no per-variant builds)
BUILD_DIR := $(ROOT_DIR)/build/linux

ECL_VER:= $(shell awk '$$2 ~ /ENCLAVE_COMMON_VERSION/ { print substr($$3, 2, length($$3) - 2); }' $(COMMON_DIR)/inc/internal/se_version.h)

ifndef DEBUG
CXXFLAGS += -DDISABLE_TRACE
CFLAGS += -DDISABLE_TRACE
endif

CXXFLAGS += -fPIC $(WERROR_FLAG) -g
CXXFLAGS += $(ADDED_INC)

CFLAGS += -fPIC $(WERROR_FLAG) -g
CFLAGS += $(ADDED_INC)

INC += -I$(SGX_HEADER_DIR)                \
       -I$(COMMON_DIR)/inc/               \
       -I$(COMMON_DIR)/inc/internal       \
       -I$(COMMON_DIR)/inc/internal/linux \
       -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/           \
       -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux      \
       -I$(LINUX_ENCLAVE_RUNTIME_DIR)/enclave_common  \
       -I$(LINUX_EXTERNAL_DIR)/sgx-emm/emm_src/include

LDFLAGS := -lwrapper -ldl
LDFLAGS += $(COMMON_LDFLAGS) -Wl,--version-script=sgx_enclave_common.lds -Wl,--gc-sections

DIR1 := $(LINUX_ENCLAVE_RUNTIME_DIR)/enclave_common
DIR2 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux

LIB += -L$(BUILD_DIR)

OBJ := sgx_enclave_common.o edmm_utility.o


vpath %.cpp $(DIR1):$(DIR2)

LIBWRAPPER                   := $(BUILD_DIR)/libwrapper.a
LIBSGX_ENCLAVE_COMMON        := libsgx_enclave_common.so
LIBSGX_ENCLAVE_COMMON_FULL   := $(LIBSGX_ENCLAVE_COMMON).$(call get_full_version,ENCLAVE_COMMON_VERSION)
LIBSGX_ENCLAVE_COMMON_MAJOR  := $(LIBSGX_ENCLAVE_COMMON).$(call get_major_version,ENCLAVE_COMMON_VERSION)
LIBSGX_ENCLAVE_COMMON_STATIC := libsgx_enclave_common.a

.PHONY: all
all: $(LIBSGX_ENCLAVE_COMMON) $(LIBSGX_ENCLAVE_COMMON_STATIC) | $(BUILD_DIR)
	$(Q)$(CP) $(LIBSGX_ENCLAVE_COMMON)        $|/$(LIBSGX_ENCLAVE_COMMON_FULL)
	$(Q)$(LN) $(LIBSGX_ENCLAVE_COMMON_FULL)   $|/$(LIBSGX_ENCLAVE_COMMON_MAJOR)
	$(Q)$(LN) $(LIBSGX_ENCLAVE_COMMON_MAJOR)  $|/$(LIBSGX_ENCLAVE_COMMON)
	$(Q)$(CP) $(LIBSGX_ENCLAVE_COMMON_STATIC) $|

$(LIBSGX_ENCLAVE_COMMON): $(OBJ) $(LIBWRAPPER)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CXX) $(CXXFLAGS) -shared -Wl,-soname=$(LIBSGX_ENCLAVE_COMMON_MAJOR) $(LIB) -o $@ $(OBJ) $(LDFLAGS)

$(LIBSGX_ENCLAVE_COMMON_STATIC): $(OBJ) $(LIBWRAPPER)
	$(Q)$(CP) $(LIBWRAPPER) $@
	$(call SAY,AR,=>,$@)
	$(Q)$(AR) rcs $@ $(OBJ)

$(OBJ): %.o: %.cpp
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(INC) $< -o $@

$(LIBWRAPPER):
	$(MAKE) -C $(COMMON_DIR)/se_wrapper/ BUILD_DIR=$(BUILD_DIR)

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean::
	$(Q)$(RM) *.o $(LIBSGX_ENCLAVE_COMMON) $(LIBSGX_ENCLAVE_COMMON_STATIC) \
		$(BUILD_DIR)/$(LIBSGX_ENCLAVE_COMMON_FULL)                  \
		$(BUILD_DIR)/$(LIBSGX_ENCLAVE_COMMON_MAJOR)                 \
		$(BUILD_DIR)/$(LIBSGX_ENCLAVE_COMMON)                       \
		$(BUILD_DIR)/$(LIBSGX_ENCLAVE_COMMON_STATIC)
	$(MAKE) -C $(COMMON_DIR)/se_wrapper/                   clean BUILD_DIR=$(BUILD_DIR)
