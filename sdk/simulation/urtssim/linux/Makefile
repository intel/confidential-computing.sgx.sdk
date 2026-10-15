#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../../../buildenv.mk

SIM_DIR := $(LINUX_SDK_DIR)/simulation
VTUNE_DIR = $(LINUX_EXTERNAL_DIR)/vtune/linux

ifndef DEBUG
CXXFLAGS += -DDISABLE_TRACE
CFLAGS += -DDISABLE_TRACE
endif

CXXFLAGS += -fPIC -DSE_SIM $(WERROR_FLAG) $(CET_FLAGS)
CFLAGS   += -fPIC -DSE_SIM $(WERROR_FLAG) $(CET_FLAGS)

PREBUILT_OPENSSL_DIR := $(ROOT_DIR)/prebuilt/dcap/openssl
CRYPTO_LIB := -L$(PREBUILT_OPENSSL_DIR)/lib/linux64 -lcrypto

CPPFLAGS += $(ADDED_INC) #for ubuntu 11 and later version
CPPFLAGS += -I$(COMMON_DIR)/inc                            \
            -I$(COMMON_DIR)/inc/internal/linux             \
            -I$(LINUX_ENCLAVE_RUNTIME_DIR)/enclave_common  \
            -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts            \
            -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser     \
            -I$(VTUNE_DIR)/include                         \
            -I$(VTUNE_DIR)/sdk/src/ittnotify               \
            -I$(PREBUILT_OPENSSL_DIR)/inc

CPPFLAGS += -I$(COMMON_DIR)/inc/internal                  \
            -I$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux     \
            -I$(SIM_DIR)/tinst                            \
            -I$(SIM_DIR)/uinst

DIR1 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/
DIR2 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux/
DIR3 := $(LINUX_ENCLAVE_RUNTIME_DIR)/urts/parser/
DIR4 := ../
DIR5 := $(LINUX_ENCLAVE_RUNTIME_DIR)/../common/src/linux
DIR6 := $(LINUX_ENCLAVE_RUNTIME_DIR)/../common/src


LDFLAGS += -L$(BUILD_DIR)
LDFLAGS += -L$(VTUNE_DIR)/sdk/src/ittnotify/ -littnotify -ldl -lpthread

OBJ1 := enclave.o         \
        tcs.o             \
        loader.o          \
        se_detect.o       \
        enclave_mutex.o   \
        enclave_thread.o  \
        routine.o         \
        urts_xsave.o      \
        se_ocalls.o       \
        cpu_features.o    \
        cpu_features_ext.o    \
        node.o

OBJ2 := urts.o             \
        misc.o             \
        sig_handler.o      \
        debugger_support.o \
        get_thread_id.o    \
        urts_emm.o

OBJ3 := section.o \
        elfparser.o \
        shared_object_parser.o

OBJ4 := enter_enclave.o \
        xsave_gnu.o

OBJ5 := enclave_creator_sim.o \
        cpusvn_util.o         \
        crypto_evp_digest.o   \
        crypto_rsa_key.o      \
	crypto_rsa3072.o

OBJ6 := $(BUILD_DIR)/obj/sim_driver_api/driver_api.o \
        $(BUILD_DIR)/obj/sim_assembly/lowlib.o \
        $(BUILD_DIR)/obj/sim_assembly/sgxsim.o \
        $(BUILD_DIR)/obj/sim_uinst/u_instructions.o  \
        $(BUILD_DIR)/obj/sim_uinst/enclave_mngr.o    \
        $(BUILD_DIR)/obj/sim_uinst/linux/get_tcs.o   \
        $(BUILD_DIR)/obj/sim_uinst/linux/set_tls.o   \
        $(BUILD_DIR)/obj/sim_uinst/linux/restore_tls.o

		
# .so links here; the objects are what must be per-variant.
OBJDIR := $(BUILD_DIR)/obj/urtssim

CPP_OBJ := $(addprefix $(OBJDIR)/, $(OBJ1) $(OBJ2) $(OBJ3) $(OBJ5))
OBJ     := $(CPP_OBJ) $(addprefix $(OBJDIR)/, $(C_OBJ) $(OBJ4))

vpath %.cpp .:$(DIR1):$(DIR2):$(DIR3):$(DIR4):$(DIR6)
vpath %.S   .:$(DIR2):$(DIR5)
vpath %.c .:$(DIR6)

LDFLAGS += $(COMMON_LDFLAGS) -Wl,--version-script=$(LINUX_ENCLAVE_RUNTIME_DIR)/urts/linux/urts.lds

# Linked per variant: a single source-tree .so would look up to date to the next
# pass, which would then publish the previous variant's binary as its own.
LIBURTSSIM_SHARED := $(BUILD_DIR)/libsgx_urts_sim.so
LIBURTS_DEPLOY := $(BUILD_DIR)/libsgx_urts_deploy.so

LDLIBS += -lwrapper $(CRYPTO_LIB) -Wl,-Bdynamic -Wl,-Bsymbolic -lsgx_uae_service_sim
SONAME = $(notdir $(LIBURTSSIM_SHARED))

.PHONY: all
all: $(LIBURTSSIM_SHARED) $(LIBURTS_DEPLOY)

.PHONY: unittests test
unittests:
	+$(MAKE) -C test all

test:
	+$(MAKE) -C test test

$(LIBURTSSIM_SHARED): simasm uinst driver_api wrapper uae_service_sim $(OBJ) $(OBJ6) ittnotify | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q)$(CXX) $(CXXFLAGS) -shared -Wl,-soname=$(SONAME) $(OBJ) $(OBJ6) $(LDFLAGS) $(LDLIBS) -o $@

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

$(OBJ6): | uinst simasm driver_api

$(addprefix $(OBJDIR)/, $(OBJ4)): $(OBJDIR)/%.o: %.S | $(OBJDIR)
	$(call SAY,AS,<=,$<)
	$(Q)$(CC) -c $(CFLAGS) $(CPPFLAGS) $< -o $@

$(CPP_OBJ): $(OBJDIR)/%.o: %.cpp | $(OBJDIR)
	$(call SAY,CXX,<=,$<)
	$(Q)$(CXX) -c $(CXXFLAGS) $(CPPFLAGS) $< -o $@

$(OBJDIR):
	$(Q)$(MKDIR) $@

.PHONY: wrapper
wrapper:
	$(MAKE) -C $(COMMON_DIR)/se_wrapper/

.PHONY: driver_api
driver_api:
	$(MAKE) -C $(SIM_DIR)/driver_api/

.PHONY: simasm
simasm:
	$(MAKE) -C $(SIM_DIR)/assembly/

.PHONY: uinst
uinst:
	$(MAKE) -C $(SIM_DIR)/uinst/

.PHONY: uae_service_sim
uae_service_sim:
	$(MAKE) -C $(SIM_DIR)/uae_service_sim/linux

.PHONY: ittnotify
ittnotify:
	CFLAGS= CXXFLAGS= $(MAKE) -C $(VTUNE_DIR)/sdk/src/ittnotify/

# buildenv.mk folds CET_LDFLAGS into COMMON_LDFLAGS only when MITIGATION_RET is
# not 1, so CET stays listed here to reach the mitigation flavors too.
$(LIBURTS_DEPLOY):../urts_deploy.c | $(BUILD_DIR)
	$(call SAY,LINK,=>,$@)
	$(Q) $(CC) -I$(COMMON_DIR)/inc $(CET_FLAGS) $(CET_LDFLAGS) $(COMMON_LDFLAGS) -shared -fPIC -Wl,-soname=libsgx_urts.so.$(call get_major_version,URTS_VERSION) $< -o $@

.PHONY: clean
clean::
	+$(MAKE) -C test clean
	$(Q)$(RM) *.o $(LIBURTSSIM_SHARED) $(LIBURTS_DEPLOY)
	$(Q)$(RM) -r $(OBJDIR)
	$(MAKE) -C $(COMMON_DIR)/se_wrapper                                    clean
	$(MAKE) -C $(SIM_DIR)/driver_api/                                      clean
	$(MAKE) -C $(SIM_DIR)/assembly/                                        clean
	$(MAKE) -C $(SIM_DIR)/uinst/                                           clean
	$(MAKE) -C $(SIM_DIR)/uae_service_sim/linux                            clean
	$(MAKE) -C $(VTUNE_DIR)/sdk/src/ittnotify/                             clean

# Last, not first: its `coverage` target would otherwise become the default
# goal ahead of `all`.
include $(ROOT_DIR)/coverage-report.mk
