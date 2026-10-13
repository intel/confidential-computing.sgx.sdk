#
# Copyright(c) 2011-2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

IPP_SOURCE = ipp-crypto
INSTALL_DIR=install
IPP_CONFIG = -Bbuild -DCMAKE_VERBOSE_MAKEFILE=on -DCMAKE_INSTALL_PREFIX=./$(INSTALL_DIR)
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
else ifeq ($(MITIGATION-CVE-2020-0551), CF)
	SUB_DIR = cve_2020_0551_cf
	PRE_CONFIG= ASM_NASM="$(CURDIR)/../../build_infrastructure/build-scripts/sgx-asm-pp.py --assembler=nasm --MITIGATION-CVE-2020-0551=CF"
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

.PHONY: all build_ipp disp preparation
all: build_ipp
	# Copy the library, header files and license to the target folder
	$(MKDIR) $(OUT_DIR)
	$(CP) $(IPP_SOURCE)/$(INSTALL_DIR)/lib/intel64/libippcp.a $(OUT_DIR)
	$(CP) $(IPP_SOURCE)/$(INSTALL_DIR)/include/* ./inc/
	patch $(IPP_SOURCE)/$(INSTALL_DIR)/include/ippcp.h -i ./inc/ippcp21u12.patch -o ./inc/ippcp.h
	$(MKDIR) license
	$(CP) $(IPP_SOURCE)/LICENSE ./license/

# Fetch (if needed) and patch the source without building; the top-level `make preparation`
# calls this, like external/openmp and external/cbor. Honors OFFLINE_BUILD.
preparation: check_stale apply_patch

# ensure_patched fetches/patches only when the stamp says so (a silent no-op once stamped).
build_ipp: ensure_patched
	cd $(IPP_SOURCE) && $(PRE_CONFIG) cmake CMakeLists.txt $(IPP_CONFIG) && cd build && make ippcp_s && make install

disp: all
	@echo Generating SGX dispatcher code
	cd $(IPP_SOURCE)/tools/ipp_custom_library_tool_python && \
		awk -F, '/IPPAPI\(/ {print $$2}' $(CURDIR)/inc/ippcp.h | awk '{print $$1}' > functions.txt && \
		python3 clt.py -g -p ./ -ff functions.txt -arch intel64 -d sse42 avx2 avx512ifma -root ../../install --prefix sgx_disp_ && \
		./build_custom_library_intel64.sh 2> /dev/null && \
		$(CP) custom_dispatcher/intel64/*.c $(CURDIR)/../../sdk/tlibcrypto/ipp/ipp_disp/intel64/

.PHONY: clean
clean:
	$(RM) -rf $(IPP_SOURCE)/build/* $(IPP_SOURCE)/$(INSTALL_DIR)/*
