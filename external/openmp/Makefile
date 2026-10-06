#
# Copyright(c) 2011-2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause
#

include ../../buildenv.mk

# Patched OpenMP source (git submodule; the superproject pins the commit, with PREP_CLONE_REF
# below as the clone fallback).
OMP_DIR = openmp_code

# Out-of-source cmake build dir and install tree, both under $(OMP_OUT). $(OMP_ROOT) holds
# one subtree per LVI flavor (BUILD_VARIANT = linux / linuxLOAD / linuxCF), so the LOAD/CF/
# default passes never share a CMake cache or objects and can run back to back without a
# clean in between.
OMP_ROOT = ./build
OMP_OUT = $(OMP_ROOT)/$(BUILD_VARIANT)
SGX_OMP_DIR = $(OMP_OUT)/trusted
SGX_OMP_BUILD = $(OMP_OUT)/cmake-trusted

# `make install` places the archive here; LIBOMP_LIB_NAME (below) names it libsgx_omp.a.
# The lib/ subdir is fixed — OpenMP installs to plain lib, never lib64.
LIBOMP = $(SGX_OMP_DIR)/lib/libsgx_omp.a

# Base cmake flags. Thin because OpenMP here is built only for the enclave.
OMP_CONFIG  = -DCMAKE_BUILD_TYPE=$(if $(DEBUG),Debug,Release)  # DEBUG normalized in buildenv.mk (defined/empty)

# Enclave settings on top: the freestanding toolchain plus the inputs the patch reads. Passing
# them as -D keeps the patch minimal and source-only (its enclave code is gated on BUILD_SGX_OPENMP).
SGX_OMP_CONFIG  = $(OMP_CONFIG)
SGX_OMP_CONFIG += -DBUILD_SGX_OPENMP=ON             # enable the patch's enclave-only code
SGX_OMP_CONFIG += -DLIBOMP_LIB_NAME=libsgx_omp      # name the archive libsgx_omp.a
SGX_OMP_CONFIG += -DLIBOMP_ENABLE_SHARED=FALSE      # static archive only (no .so in an enclave)
SGX_OMP_CONFIG += -DLIBOMP_ENABLE_ASSERTIONS=FALSE  # no assert() (enclave has no stdio to report them)
SGX_OMP_CONFIG += -DCMAKE_C_COMPILER_WORKS=TRUE -DCMAKE_CXX_COMPILER_WORKS=TRUE      # skip cmake's compiler probe (freestanding toolchain)
SGX_OMP_CONFIG += -DCMAKE_CXX_FLAGS="$(patsubst -fpie, -fpic, $(ENCLAVE_CXXFLAGS))"  # enclave CXXFLAGS, PIC not PIE
SGX_OMP_CONFIG += -DSGX_PROGRAM_SEARCH_PATH="$(EXT_BINUTILS_DIR)" # mitigated as/ld for the LVI flavors

# Fetch/patch/stamp the source idempotently: set the inputs, then include the shared helper
# (it defines CHECK_SOURCE/NEED_PATCH and the preparation/check_stale/apply_patch targets).
PREP_SRC := $(OMP_DIR)
PREP_PATCH := 0001-Enable-OpenMP-in-SGX.patch
PREP_PROBE := $(OMP_DIR)/final/CMakeLists.txt
PREP_CLONE_URL := https://github.com/llvm-mirror/openmp.git
PREP_CLONE_REF := svn-tags/RELEASE_801
# Opt-in "<file>:<marker>": a marker the patch adds to a TRACKED file, so a stamp left behind
# by a reverted checkout does not pass as "patched".
PREP_PATCHED_PROBE := final/CMakeLists.txt:SGX_PROGRAM_SEARCH_PATH
include ../prepare_submodule.mk

# Pin the default goal so reordering targets can't silently change what a bare `make` builds.
.DEFAULT_GOAL := all

.PHONY: all preparation
# Build the enclave archive, then copy it into $(BUILD_DIR) where the SDK collects it for packaging.
all: check_stale $(CHECK_SOURCE) $(NEED_PATCH) $(LIBOMP) | $(BUILD_DIR)
	@$(CP) $(LIBOMP) $(BUILD_DIR)/libsgx_omp.a

# Fetch (if needed) and patch the source without building. Honors OFFLINE_BUILD.
preparation: check_stale apply_patch

$(BUILD_DIR):
	@$(MKDIR) $@

# $(NEED_PATCH) forces fetch/patch before configure (it is empty once the source is stamped).
# Configure out-of-source, build, then install the archive into $(SGX_OMP_DIR).
$(LIBOMP): $(NEED_PATCH)
	@echo "GEN  =>  $(LIBOMP)"
	@cmake -S $(abspath $(OMP_DIR)/final) -B $(SGX_OMP_BUILD) $(SGX_OMP_CONFIG) -DCMAKE_INSTALL_PREFIX=$(abspath $(SGX_OMP_DIR))
	@$(MAKE) -C $(SGX_OMP_BUILD)
	@$(MAKE) -C $(SGX_OMP_BUILD) install

.PHONY: clean_legacy
# One-off: before the per-variant split these trees sat directly under build/.
# Paths are literal, never variables, so an overridden build dir cannot widen the delete.
clean_legacy:
	@$(RM) -rf build/trusted build/cmake-trusted

# Drops every flavor's tree, not just the one this pass configured. Names the
# variants instead of removing $(OMP_ROOT); the root goes only once it is empty.
.PHONY: clean
clean: clean_legacy
	$(RM) -rf $(addprefix $(OMP_ROOT)/,$(SGX_BUILD_VARIANTS)) $(BUILD_DIR)/libsgx_omp.a
	@rmdir --ignore-fail-on-non-empty $(OMP_ROOT) 2>/dev/null || true

.PHONY: rebuild
rebuild:
	 $(MAKE) clean
	 $(MAKE) all
