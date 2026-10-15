#
# Copyright(c) 2011-2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

IPP_SOURCE = ipp-crypto
# Per-variant trees (SUB_DIR is set below): the three mitigation flavours
# differ in CMAKE_C_FLAGS as well as the assembler, so they cannot share one
# build directory. Keeping them apart is what lets `make ipp` drop the clean
# it used to need between passes.
INSTALL_DIR=install_$(SUB_DIR)
IPP_BUILD_DIR=build_$(SUB_DIR)
IPP_CONFIG = -B$(IPP_BUILD_DIR) -DCMAKE_INSTALL_PREFIX=./$(INSTALL_DIR)
# Turn off the build of Crypto Multi Buffer library
IPP_CONFIG += -DNO_CRYPTO_MB:BOOL=TRUE
# Ignore the CMAKE C/C++ compiler check to avoid conflicts with mitigation options
IPP_CONFIG += -DCMAKE_C_COMPILER_WORKS=TRUE -DCMAKE_CXX_COMPILER_WORKS=TRUE 
ARCH = intel64
IPP_CONFIG += -DARCH=$(ARCH)

ENC_FLAGS = $(patsubst -fpie, -fpic, $(ENCLAVE_CFLAGS))
# ipp-crypto requires system header files
ENC_CFLAGS = $(patsubst -nostdinc, , $(ENC_FLAGS))
ENC_CXXFLAGS = $(ENC_CFLAGS)

IPP_CONFIG += -DCMAKE_C_FLAGS="$(ENC_CFLAGS)"
IPP_CONFIG += -DCMAKE_CXX_FLAGS="$(ENC_CXXFLAGS)"

# enables all FIPS-compliance changes in ipp-crypto
IPP_CONFIG += -DIPPCP_FIPS_MODE=on  -DFIPS_CUSTOM_IPPCP_API_HEADER=$(CURDIR)/inc/sgx_ippcp.h

SUB_DIR = no_mitigation
ifeq ($(MITIGATION-CVE-2020-0551), LOAD)
	SUB_DIR = cve_2020_0551_load
	PRE_CONFIG= ASM_NASM="$(CURDIR)/../../build_infrastructure/build-scripts/sgx-asm-pp.py --assembler=nasm --MITIGATION-CVE-2020-0551=LOAD"
	NEEDS_MITIGATION_CHECK := 1
else ifeq ($(MITIGATION-CVE-2020-0551), CF)
	SUB_DIR = cve_2020_0551_cf
	PRE_CONFIG= ASM_NASM="$(CURDIR)/../../build_infrastructure/build-scripts/sgx-asm-pp.py --assembler=nasm --MITIGATION-CVE-2020-0551=CF"
	NEEDS_MITIGATION_CHECK := 1
endif
OUT_DIR = lib/linux/$(ARCH)/$(SUB_DIR)/

# The reproducible (NIX) build prepares the source before entering the container, so it
# must never reach the network from here: a missing source fails with a clear error instead.
ifeq ($(origin NIX_STORE), environment)
OFFLINE_BUILD := 1
endif

# Fetch/patch/stamp the source idempotently: set the inputs, then include the shared helper
# (it defines CHECK_SOURCE/NEED_PATCH and the prepare_code/check_stale/apply_patch targets).
PREP_SRC := $(IPP_SOURCE)
PREP_PATCH := 0001-Cryptography-Primitives-for-SGX.patch
PREP_PROBE := $(IPP_SOURCE)/CMakeLists.txt
PREP_CLONE_URL := https://github.com/intel/cryptography-primitives.git
# The tag the superproject gitlink pins (the same-named cryptography-primitives_2_3_0 branch
# has moved past it).
PREP_CLONE_REF := v2.3.0
# Opt-in "<file>:<marker>": a marker the patch adds to a TRACKED file, so a stamp left behind
# by a reverted checkout does not pass as "patched".
PREP_PATCHED_PROBE := sources/cmake/linux/GNU8.2.0.cmake:-Wno-stringop-overflow
include ../prepare_submodule.mk

# Pin the default goal so reordering targets can't silently change what a bare `make` builds.
.DEFAULT_GOAL := all

.PHONY: all build_ipp disp preparation check_mitigation_toolchain

# ./inc and ./license are shared by every flavour (their content does not vary
# by mitigation) and flavours may build concurrently, so each flavour stages the
# final files in its own tree and renames them into place: a reader never sees a
# partial or not-yet-patched header, and concurrent writers converge.
EXPORT_STAGE = $(IPP_SOURCE)/$(INSTALL_DIR)/sgx_export
all: build_ipp
	@# Copy the library, header files and license to the target folder
	$(Q)$(MKDIR) $(OUT_DIR)
	$(Q)$(CP) $(IPP_SOURCE)/$(INSTALL_DIR)/lib/intel64/libippcp.a $(OUT_DIR)
	$(Q)$(RM) -rf $(EXPORT_STAGE)
	$(Q)$(MKDIR) $(EXPORT_STAGE)/inc $(EXPORT_STAGE)/license ./license
	$(Q)$(CP) $(IPP_SOURCE)/$(INSTALL_DIR)/include/* $(EXPORT_STAGE)/inc/
	$(call SAY,GEN,=>,./inc/ippcp.h)
	$(Q)patch $(IPP_SOURCE)/$(INSTALL_DIR)/include/ippcp.h -i ./inc/ippcp21u12.patch -o $(EXPORT_STAGE)/inc/ippcp.h
	$(Q)$(CP) $(IPP_SOURCE)/LICENSE $(EXPORT_STAGE)/license/
	$(Q)mv -f $(EXPORT_STAGE)/inc/* ./inc/
	$(Q)mv -f $(EXPORT_STAGE)/license/* ./license/
	$(Q)$(RM) -rf $(EXPORT_STAGE)

# Only the LOAD/CF mitigation variants need the system assembler to support the
# CVE-2020-0551 options; the no-mitigation build never requests them. Mirrors
# the top-level check_mitigation_toolchain gate on the sdk/ipp targets, so the
# documented direct `make MITIGATION-CVE-2020-0551=LOAD|CF` build path in
# README.md also fails fast with a descriptive error instead of falling
# through to a raw compiler/assembler diagnostic.
ifeq ($(NEEDS_MITIGATION_CHECK), 1)
check_mitigation_toolchain:
	$(Q)../../build_infrastructure/build-scripts/check-lvi-mitigation-toolchain.sh $(CC)
	$(Q)../../build_infrastructure/build-scripts/check-lvi-mitigation-toolchain.sh $(CXX)
else
check_mitigation_toolchain: ;
endif

# Reconfigure only when the configure inputs change. Re-running cmake
# regenerates the dispatcher sources and CPU-specific headers that every object
# depends on, so an unconditional configure would turn every rebuild into a full
# one now that the trees persist. The recorded command covers the flags and the
# assembler wrapper; on any change the tree is reconfigured from scratch, as the
# old clean-before-build flow did.
IPP_CONFIGURE = $(PRE_CONFIG) cmake CMakeLists.txt $(IPP_CONFIG)
IPP_CONFIGURE_ID = CC=$(CC) CXX=$(CXX) $(IPP_CONFIGURE)
IPP_CONFIGURE_STAMP = $(IPP_BUILD_DIR)/sgx_configure.cmd

# $(MAKE), not a literal make: GNU make only hands the jobserver to a recipe
# line it recognises as recursive, so a literal `make` here silently ran the
# whole IPP build at -j1 ("jobserver unavailable: using -j1"). make runs such
# lines even under `make -n`, so configure stays on a line of its own and a dry
# run only reports the build (the tree may not be configured yet).
DRY_RUN := $(findstring n,$(firstword -$(MAKEFLAGS)))

# Fetch (if needed) and patch the source without building; the top-level `make preparation`
# calls this, like external/openmp and external/cbor. Honors OFFLINE_BUILD.
preparation: check_stale apply_patch

# ensure_patched fetches/patches only when the stamp says so (a silent no-op once stamped),
# under a flock, so concurrent flavour builds cannot race on the submodule.
build_ipp: check_mitigation_toolchain ensure_patched
	$(call SAY,GEN,=>,$(IPP_SOURCE)/$(IPP_BUILD_DIR))
	$(Q)cd $(IPP_SOURCE) && \
	if ! printf '%s\n' '$(subst ','\'',$(IPP_CONFIGURE_ID))' | cmp -s - $(IPP_CONFIGURE_STAMP); then \
		$(RM) -rf $(IPP_BUILD_DIR) && \
		$(IPP_CONFIGURE) && \
		printf '%s\n' '$(subst ','\'',$(IPP_CONFIGURE_ID))' > $(IPP_CONFIGURE_STAMP); \
	fi
ifeq ($(DRY_RUN),)
	cd $(IPP_SOURCE)/$(IPP_BUILD_DIR) && $(MAKE) ippcp_s
# The install tree persists too: refresh it so it mirrors this build exactly.
	$(Q)$(RM) -rf $(IPP_SOURCE)/$(INSTALL_DIR)
	cd $(IPP_SOURCE)/$(IPP_BUILD_DIR) && $(MAKE) install
else
	@echo "dry run: would build ippcp_s in $(IPP_SOURCE)/$(IPP_BUILD_DIR) and install it to $(IPP_SOURCE)/$(INSTALL_DIR)"
endif

disp: all
	$(call SAY,GEN,=>,$(CURDIR)/../../sdk/tlibcrypto/ipp/ipp_disp/intel64)
	$(Q)cd $(IPP_SOURCE)/tools/ipp_custom_library_tool_python && \
		awk -F, '/IPPAPI\(/ {print $$2}' $(CURDIR)/inc/ippcp.h | awk '{print $$1}' > functions.txt && \
		python3 clt.py -g -p ./ -ff functions.txt -arch intel64 -d sse42 avx2 avx512ifma -root ../../$(INSTALL_DIR) --prefix sgx_disp_ && \
		./build_custom_library_intel64.sh 2> /dev/null && \
		$(CP) custom_dispatcher/intel64/*.c $(CURDIR)/../../sdk/tlibcrypto/ipp/ipp_disp/intel64/

.PHONY: clean
clean:
# build_*/install_* are the per-variant trees; build/ and install/ are the
# pre-split layout (the source is now gated by the .sgx_patched stamp instead).
	$(Q)$(RM) -rf $(IPP_SOURCE)/build_* $(IPP_SOURCE)/install_*
	$(Q)$(RM) -rf $(IPP_SOURCE)/build $(IPP_SOURCE)/install
