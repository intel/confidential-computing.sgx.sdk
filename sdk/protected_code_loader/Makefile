#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

# PCL library makefile

include ../../buildenv.mk

ifndef VERBOSE
    PCLVERBOSE := @
else
    PCLVERBOSE :=
endif

ifeq ($(ARCH), x86)
    $(error x86 build is not supported, only x64!!)
endif

# Per-variant object directory (BUILD_DIR is set per-variant in buildenv.mk).
# Keeping objects out-of-tree is what lets the LOAD/CF/default passes coexist
# without a clean in between.
OBJDIR              := $(BUILD_DIR)/obj/pcl
# output dir for simulation build objects (kept under the per-variant OBJDIR)
SIM_OBJ_DIR         := $(OBJDIR)/simulation/


PCL_SIM_LIB         := $(OBJDIR)/libsgx_pclsim.a
PCL_LIB             := $(OBJDIR)/libsgx_pcl.a

# source files
PCL_ASM_FILES       := crypto/pcl_vpaes-x86_64.s \
                       crypto/pcl_ghash-x86_64.s

PCL_CPP_FILES       := pcl_entry.cpp                 \
                       pcl_mem.cpp                   \
                       crypto/pcl_crypto.cpp         \
                       unseal/pcl_tSeal.cpp          \
                       unseal/pcl_sgx_get_key.cpp    \
                       unseal/pcl_tSeal_util.cpp     \
                       unseal/pcl_tSeal_internal.cpp

PCL_C_FILES        := crypto/pcl_sha256.c    \
                      crypto/pcl_gcm128.c 

# files for simulation mode
PCL_SIM_C_FILES		:= $(PCL_C_FILES) crypto/pcl_cmac.c
PCL_SIM_CPP_FILES	:= $(PCL_CPP_FILES) unseal/sim/pcl_deriv.cpp unseal/sim/pcl_t_instructions.cpp

# object files
PCL_CPP_OBJECTS			:= $(addprefix $(OBJDIR)/, $(PCL_CPP_FILES:%.cpp=%.o))
PCL_C_OBJECTS			:= $(addprefix $(OBJDIR)/, $(PCL_C_FILES:%.c=%.o))
PCL_ASM_OBJECTS			:= $(addprefix $(OBJDIR)/, $(PCL_ASM_FILES:%.s=%.o))

# simulation objects
PCL_SIM_CPP_OBJECTS		:= $(PCL_SIM_CPP_FILES:%.cpp=$(SIM_OBJ_DIR)%.o)
PCL_SIM_C_OBJECTS		:= $(PCL_SIM_C_FILES:%.c=$(SIM_OBJ_DIR)%.o)

# build flags
PCL_INCLUDE_PATH	:= -I$(COMMON_DIR)/inc \
                       -I$(COMMON_DIR)/inc/tlibc \
                       -I$(COMMON_DIR)/inc/internal \
                       -I./crypto \
                       -I./unseal \
                       -I/usr/include \
                       -I/usr/include/x86_64-linux-gnu \
                       -I./ 

TCFLAGS := $(filter-out -ffunction-sections -fdata-sections, $(CFLAGS))
TCXXFLAGS := $(filter-out -ffunction-sections -fdata-sections, $(CXXFLAGS))
PCL_LIB_C_FLAGS := $(TCFLAGS) $(ENCLAVE_CFLAGS) $(PCL_INCLUDE_PATH)
PCL_LIB_CPP_FLAGS := $(TCXXFLAGS) $(ENCLAVE_CXXFLAGS) $(PCL_INCLUDE_PATH)


PCL_SIM_LIB_C_FLAGS := $(TCFLAGS) $(ENCLAVE_CFLAGS) -DSE_SIM=1 $(PCL_INCLUDE_PATH) -I$(LINUX_SDK_DIR)/simulation/tinst
PCL_SIM_LIB_CPP_FLAGS := $(TCXXFLAGS) $(ENCLAVE_CXXFLAGS) -DSE_SIM=1 $(PCL_INCLUDE_PATH) -I$(LINUX_SDK_DIR)/simulation/tinst

# optimize bug on GCC 13.3.2(ubuntu23.10) and gcc 12.2 debian12, we need to disable optimize when build with GCC 12
# CC_NO_LESS_THAN_12 is defined in the main buildenv.mk
ifeq ($(CC_NO_LESS_THAN_12), 1)
PCL_LIB_C_FLAGS += -DTURN_OFF_O2
PCL_LIB_CPP_FLAGS += -DTURN_OFF_O2
PCL_SIM_LIB_C_FLAGS += -DTURN_OFF_O2
PCL_SIM_LIB_CPP_FLAGS += -DTURN_OFF_O2
endif

# Relocate every allocable PCL section into the non-encrypted .nip* sections.
# sgx_encrypt (sdk/encrypt_enclave, can_modify()) keeps ONLY a fixed whitelist
# in the clear (.nipx/.nipd/.niprod); any other allocable section in a PCL
# enclave is encrypted. objcopy --rename-section matches an exact name, so the
# TCFLAGS/TCXXFLAGS filter-out of -ffunction-sections/-fdata-sections above is
# necessary but not sufficient: at -O2 GCC still splits out .text.unlikely for a
# cold function, .rodata.str1.1 for a string literal and .data.rel.* for
# relocated const data. Rename every .text*/.rodata*/.data* instead, and fail
# the recipe on the first error so a partial rename can never ship.
define rename_nip_sections
sections=`$(READELF) -SW $(1)` || exit 1; \
for sec in `echo "$$sections" | sed -n 's/.*\] \(\.[^[:space:]]*\).*/\1/p'`; do \
	case $$sec in \
	.text*)   $(OBJCOPY) --rename-section $$sec=$(NIPX) $(1) || exit 1 ;; \
	.rodata*) $(OBJCOPY) --rename-section $$sec=$(NIPRODT) $(1) || exit 1 ;; \
	.data*)   $(OBJCOPY) --rename-section $$sec=$(NIPD) $(1) || exit 1 ;; \
	esac; \
done
endef

# Backstop for the above: a section that escapes .nip* is encrypted and only
# faults at enclave load, so turn it into a build error here instead.
define assert_nip_only
sections=`$(READELF) -SW $(1)` || exit 1; \
left=`echo "$$sections" | sed -n 's/.*\] \(\.[^[:space:]]*\) .*/\1/p' | grep -E '^\.(text|rodata|data)' | sort -u | tr '\n' ' '`; \
if [ -n "$$left" ]; then \
	echo "ERROR: $(1): section(s) outside $(NIPX)/$(NIPD)/$(NIPRODT) would be encrypted: $$left" >&2; \
	exit 1; \
fi
endef

# targets
.PHONY: all

all: | $(BUILD_DIR) 
	$(PCLVERBOSE)$(MAKE) $(PCL_LIB)
	$(PCLVERBOSE)$(CP) $(PCL_LIB) $|
# libsgx_pclsim.a is the simulation half. It is listed only in sdk_x64.txt, so the
# installer takes it from the default pass and the LOAD/CF passes were building it
# to be thrown away. See COMPONENTS_DEFAULT_ONLY in sdk/Makefile.source.
ifneq ($(SKIP_MITIGATION_INDEPENDENT),1)
	$(PCLVERBOSE)$(MAKE) $(PCL_SIM_LIB)
	$(PCLVERBOSE)$(CP) $(PCL_SIM_LIB) $|
endif

$(BUILD_DIR):
	$(PCLVERBOSE)$(MKDIR) $@

.PHONY: $(PCL_LIB)
$(PCL_LIB):$(PCL_CPP_OBJECTS) $(PCL_ASM_OBJECTS) $(PCL_C_OBJECTS)
	@echo "library build with DEBUG =" $(DEBUG)
	$(PCLVERBOSE)$(AR) -rc $@ $^
	$(PCLVERBOSE)$(call assert_nip_only,$@)
	@echo "AR   <=  $@"

    
.PHONY: $(PCL_SIM_LIB)
$(PCL_SIM_LIB):$(PCL_SIM_CPP_OBJECTS) $(PCL_ASM_OBJECTS) $(PCL_SIM_C_OBJECTS)
	@echo "library build with DEBUG =" $(DEBUG)
	$(PCLVERBOSE)$(AR) -rc $@ $^
	$(PCLVERBOSE)$(call assert_nip_only,$@)
	@echo "AR   <=  $@"


$(OBJDIR)/%.o: %.s
	$(PCLVERBOSE)mkdir -p $(@D)
	$(PCLVERBOSE)$(CC) $(PCL_LIB_C_FLAGS) -c $< -o $@ 
	$(PCLVERBOSE)$(call rename_nip_sections,$@)
	@echo "CC  <=  $<"

$(OBJDIR)/%.o: %.c
	$(PCLVERBOSE)mkdir -p $(@D)
	$(PCLVERBOSE)$(CC) $(PCL_LIB_C_FLAGS) -c $< -o $@
	$(PCLVERBOSE)$(call rename_nip_sections,$@)
	@echo "CC  <=  $<"

$(OBJDIR)/%.o: %.cpp
	$(PCLVERBOSE)mkdir -p $(@D)
	$(PCLVERBOSE)$(CXX) $(PCL_LIB_CPP_FLAGS) -c $< -o $@
	$(PCLVERBOSE)$(call rename_nip_sections,$@)
	@echo "CXX  <=  $<"

# Simulation objects
$(SIM_OBJ_DIR)%.o: %.s
	$(PCLVERBOSE)mkdir -p $(@D)
	$(PCLVERBOSE)$(CC) $(PCL_SIM_LIB_C_FLAGS) -c $< -o $@ 
	$(PCLVERBOSE)$(call rename_nip_sections,$@)
	@echo "CC  <=  $<"

$(SIM_OBJ_DIR)%.o: %.c
	$(PCLVERBOSE)mkdir -p $(@D)
	$(PCLVERBOSE)$(CC) $(PCL_SIM_LIB_C_FLAGS) -c $< -o $@
	$(PCLVERBOSE)$(call rename_nip_sections,$@)
	@echo "CC  <=  $<"

$(SIM_OBJ_DIR)%.o: %.cpp
	$(PCLVERBOSE)mkdir -p $(@D)
	$(PCLVERBOSE)$(CXX) $(PCL_SIM_LIB_CPP_FLAGS) -c $< -o $@
	$(PCLVERBOSE)$(call rename_nip_sections,$@)
	@echo "CXX  <=  $<"

.PHONY: clean_legacy
# One-off: the pre-per-variant build compiled in-source and archived here. Paths
# are literal, never variables, so an overridden build dir cannot widen the delete.
clean_legacy:
	$(PCLVERBOSE)$(RM) -r *.o crypto/*.o unseal/*.o libsgx_pcl.a libsgx_pclsim.a simulation/

.PHONY: clean
clean: clean_legacy
	$(PCLVERBOSE)$(RM) -rf $(OBJDIR) $(BUILD_DIR)/libsgx_pcl.a $(BUILD_DIR)/libsgx_pclsim.a

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all
