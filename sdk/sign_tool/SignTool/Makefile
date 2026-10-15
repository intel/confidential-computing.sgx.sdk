#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../../buildenv.mk

FLAGS = -fpie $(WERROR_FLAG) $(CET_FLAGS)

ifdef DEBUG
FLAGS += -DSE_DEBUG_LEVEL=SE_TRACE_DEBUG
else
FLAGS += -DSE_DEBUG_LEVEL=SE_TRACE_ERROR
endif
CFLAGS += $(FLAGS)
CXXFLAGS += $(FLAGS)
LDFLAGS := -pie $(COMMON_LDFLAGS) -Wno-odr

PREBUILT_OPENSSL_DIR := $(ROOT_DIR)/prebuilt/dcap/openssl
CRYPTO_LIB := -L$(PREBUILT_OPENSSL_DIR)/lib/linux64 -lcrypto

INC += $(ADDED_INC)
INC +=  -I$(COMMON_DIR)/inc                         \
        -I$(COMMON_DIR)/inc/internal                \
        -I$(COMMON_DIR)/inc/internal/linux/         \
        -I$(LINUX_ENCLAVE_RUNTIME_DIR)/enclave_common           \
        -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts                     \
        -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux               \
        -I$(LINUX_EXTERNAL_DIR)/tinyxml2            \
        -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser              \
        -I$(PREBUILT_OPENSSL_DIR)/inc               \
        -I$(SGX_EMM_INC_DIR)

DIR1 := $(LINUX_EXTERNAL_DIR)/tinyxml2/
DIR2 := $(COMMON_DIR)/src/
DIR3 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/
DIR4 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux
DIR5 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser
DIR6 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser/linux

OBJDIR := $(BUILD_DIR)/obj/sign_tool

OBJ1 := manage_metadata.o      \
        enclave_creator_sign.o \
        sign_tool.o            \
        parse_key_file.o       \
        util_st.o

OBJ2 := sgx_memset_s.o crypto_evp_digest.o crypto_rsa_key.o crypto_rsa3072.o

OBJ3 := tinyxml2.o

OBJ4 := loader.o     \
        se_detect.o  \
        shared_object_parser.o

CPP_OBJS := $(addprefix $(OBJDIR)/, $(OBJ1) $(OBJ2) $(OBJ3) $(OBJ4))
C_OBJS   := $(addprefix $(OBJDIR)/, se_trace.o se_map.o)
OBJS     := $(CPP_OBJS) $(C_OBJS)

vpath %.cpp $(DIR1):$(DIR2):$(DIR3):$(DIR4):$(DIR5):$(DIR6)

.PHONY: all
all: $(BUILD_DIR)/sgx_sign

.PHONY: unittests test
unittests:
	+$(MAKE) -C test all

test:
	+$(MAKE) -C test test

$(BUILD_DIR) $(OBJDIR):
	$(Q)$(MKDIR) $@

$(BUILD_DIR)/sgx_sign: PRIVATE_LDLIBS  := -lpthread -lenclaveparser $(CRYPTO_LIB) -ldl
$(BUILD_DIR)/sgx_sign: PRIVATE_LDFLAGS := -L$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser $(LDFLAGS)

$(BUILD_DIR)/sgx_sign: $(OBJS) enclaveparser | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CXX) $(CXXFLAGS) $(OBJS) $(PRIVATE_LDFLAGS) $(PRIVATE_LDLIBS) -o $@

$(CPP_OBJS): $(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) $(CXXFLAGS) $(INC) -c $< -o $@

$(C_OBJS):   $(OBJDIR)/%.o: $(DIR2)%.c | $(OBJDIR)
	$(call SAY,CC,<=,$<)
	$(Q)$(CC) $(CFLAGS) $(INC) -c $< -o $@

.PHONY: clean
clean:
	+$(MAKE) -C test clean
	$(Q)$(RM) *~ *.o sgx_sign $(OBJS) $(BUILD_DIR)/sgx_sign
	$(MAKE) -C $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser/ clean

.PHONY: enclaveparser
enclaveparser:
	$(MAKE) -C $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser/ SIGN_TOOL=1

# Last, not first: its `coverage` target would otherwise become the default
# goal ahead of `all`.
include $(ROOT_DIR)/coverage-report.mk
