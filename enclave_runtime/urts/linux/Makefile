#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../../buildenv.mk

# PSW components always use build/linux (no per-variant builds)
BUILD_DIR := $(ROOT_DIR)/build/linux

ifndef DEBUG
CXXFLAGS += -DDISABLE_TRACE
CFLAGS += -DDISABLE_TRACE
endif

CXXFLAGS += -fPIC $(WERROR_FLAG) -g
CXXFLAGS += $(ADDED_INC)

CFLAGS += -fPIC $(WERROR_FLAG) -g
CFLAGS += $(ADDED_INC)

VTUNE_DIR = $(LINUX_EXTERNAL_DIR)/vtune/linux
PREBUILT_OPENSSL_DIR := $(ROOT_DIR)/prebuilt/dcap/openssl
CRYPTO_LIB := -L$(PREBUILT_OPENSSL_DIR)/lib/linux64 -lcrypto

INC += -I$(SGX_HEADER_DIR)                \
       -I$(COMMON_DIR)/inc/               \
       -I$(COMMON_DIR)/inc/internal       \
       -I$(COMMON_DIR)/inc/internal/linux \
       -I$(LINUX_ENCLAVE_RUNTIME_DIR)/enclave_common  \
       -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/           \
       -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux      \
       -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser     \
       -I$(VTUNE_DIR)/include \
       -I$(VTUNE_DIR)/sdk/src/ittnotify   \
       -I$(PREBUILT_OPENSSL_DIR)/inc \
       -I$(LINUX_EXTERNAL_DIR)/sgx-emm/emm_src/include

LDFLAGS := -lwrapper
LDFLAGS += $(COMMON_LDFLAGS) -Wl,-Bdynamic -L$(BUILD_DIR) -lsgx_enclave_common -lpthread
LDFLAGS += -L$(VTUNE_DIR)/sdk/src/ittnotify -littnotify -ldl $(CRYPTO_LIB)
LDFLAGS += -Wl,--version-script=urts.lds -Wl,--gc-sections

DIR1 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux
DIR2 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts
DIR3 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser
DIR4 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser/linux
DIR5 := $(LINUX_ENCLAVE_RUNTIME_DIR)/../common/src/linux
DIR6 := $(LINUX_ENCLAVE_RUNTIME_DIR)/../common/src

LIB += -L$(BUILD_DIR)

OBJ1 := loader.o          \
        node.o            \
        se_detect.o       \
        enclave.o         \
        tcs.o             \
        enclave_mutex.o   \
        enclave_thread.o   \
        routine.o         \
        urts_xsave.o      \
        se_ocalls.o       \
        cpu_features.o    \
        cpu_features_ext.o    \
        urts_version.o    \
        enclave_creator_hw_com.o 

OBJ2 := urts.o               \
        enclave_creator_hw.o \
        misc.o               \
        sig_handler.o        \
        debugger_support.o   \
        get_thread_id.o      \
        prd_css_util.o       \
        urts_emm.o           \
        edmm_utility.o

OBJ3 := enter_enclave.o \
        xsave_gnu.o

OBJ4 := section.o \
        elfparser.o \
        shared_object_parser.o

OBJ5 := crypto_evp_digest.o crypto_rsa_key.o crypto_rsa3072.o

CPP_OBJ := $(OBJ1) $(OBJ2) $(OBJ4) $(OBJ5)
URTS_OBJ     := $(OBJ3) $(OBJ1) $(OBJ2) $(OBJ4) $(OBJ5)


vpath %.cpp $(DIR1):$(DIR2):$(DIR3):$(DIR4):$(DIR6)
vpath %.S   $(DIR1):$(DIR5)

LIBWRAPPER            := $(BUILD_DIR)/libwrapper.a
LIBSGX_ENCLAVE_COMMON := libsgx_enclave_common.a
LIBURTS               := libsgx_urts.so
LIBURTS_FULL          := $(LIBURTS).$(call get_full_version,URTS_VERSION)
LIBURTS_MAJOR         := $(LIBURTS).$(call get_major_version,URTS_VERSION)

.PHONY: all
all: $(LIBURTS) | $(BUILD_DIR)
	$(Q)$(CP) $(LIBURTS)          $|/$(LIBURTS_FULL)
	$(Q)$(LN) $(LIBURTS_FULL)     $|/$(LIBURTS_MAJOR)
	$(Q)$(LN) $(LIBURTS_MAJOR)    $|/$(LIBURTS)

.PHONY: unittests test
unittests:
	+$(MAKE) -C test all

test:
	+$(MAKE) -C test test

$(LIBURTS): $(URTS_OBJ) $(LIBWRAPPER) $(LIBSGX_ENCLAVE_COMMON) ittnotify
	$(call SAY,LINK,=>,$@)
	$(Q)$(CXX) $(CXXFLAGS) -shared -Wl,-soname=$(LIBURTS_MAJOR) $(LIB) -o $@ $(URTS_OBJ) $(LDFLAGS)

$(CPP_OBJ): %.o: %.cpp
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(INC) $< -o $@

$(OBJ3): %.o: %.S
	$(call SAY,AS,<=,$<)
	$(Q)$(CC) -c $(CFLAGS) $(INC) $< -o $@

$(LIBWRAPPER):
	$(MAKE) -C $(COMMON_DIR)/se_wrapper/ BUILD_DIR=$(BUILD_DIR)

$(LIBSGX_ENCLAVE_COMMON):
	$(MAKE) -C $(LINUX_ENCLAVE_RUNTIME_DIR)/enclave_common/ BUILD_DIR=$(BUILD_DIR)

.PHONY: ittnotify
ittnotify:
	CFLAGS= CXXFLAGS= $(MAKE) -C $(VTUNE_DIR)/sdk/src/ittnotify

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

.PHONY: clean
clean::
	+$(MAKE) -C test clean
	$(Q)$(RM) *.o $(LIBURTS) \
		$(BUILD_DIR)/$(LIBURTS)           \
		$(BUILD_DIR)/$(LIBURTS_FULL)      \
		$(BUILD_DIR)/$(LIBURTS_MAJOR)
	$(MAKE) -C $(COMMON_DIR)/se_wrapper/                    clean BUILD_DIR=$(BUILD_DIR)
	$(MAKE) -C $(LINUX_ENCLAVE_RUNTIME_DIR)/enclave_common/ clean BUILD_DIR=$(BUILD_DIR)
	$(MAKE) -C $(VTUNE_DIR)/sdk/src/ittnotify               clean

# Last, not first: its `coverage` target would otherwise become the default
# goal ahead of `all`.
include $(ROOT_DIR)/coverage-report.mk
