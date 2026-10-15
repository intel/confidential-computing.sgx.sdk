#
# Copyright (C) 2011-2026 Intel Corporation. All rights reserved.
#
# Redistribution and use in source and binary forms, with or without
# modification, are permitted provided that the following conditions
# are met:
#
#   * Redistributions of source code must retain the above copyright
#     notice, this list of conditions and the following disclaimer.
#   * Redistributions in binary form must reproduce the above copyright
#     notice, this list of conditions and the following disclaimer in
#     the documentation and/or other materials provided with the
#     distribution.
#   * Neither the name of Intel Corporation nor the names of its
#     contributors may be used to endorse or promote products derived
#     from this software without specific prior written permission.
#
# THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
# "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
# LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
# A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
# OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
# SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
# LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
# DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
# THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
# (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
# OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
#
#

include ../../buildenv.mk

PB_DIR = protobuf_code
# Build tree lives beside the submodules, like openmp/cbor/libcxxrt/sgx-emm, not
# inside them -- a nested git repo ignores the top-level .gitignore.
PB_ROOT = ./build
# One subtree per LVI flavor (BUILD_VARIANT = linux / linuxLOAD / linuxCF) so the
# LOAD/CF/default passes don't reuse each other's objects without a clean in between.
PB_OUT = $(PB_ROOT)/$(BUILD_VARIANT)
PB_BUILD = $(PB_OUT)/tlibPB
# protoc is a host tool built from CET_FLAGS, CET_LDFLAGS and BUILD_ID_LDFLAGS alone --
# nothing in its recipe varies by MITIGATION-CVE-2020-0551 -- and sdk/Makefile.source only
# asks for it on the default pass, so its tree sits beside the per-flavor ones rather than
# inside one.
PB_PROTOC_BUILD = $(PB_ROOT)/protocPB
LIBPB = $(PB_BUILD)/libprotobuf.a
PROTOCPB = $(PB_PROTOC_BUILD)/protoc
INCLUDEPB = $(PB_DIR)/src/google/protobuf
ABSEIL_DIR = abseil-cpp
DEST_LIBRARY_NAME = libsgx_protobuf.a

PB_CONFIG = -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER_WORKS=TRUE -DCMAKE_CXX_COMPILER_WORKS=TRUE
ifdef DEBUG
	PB_CONFIG = -DCMAKE_BUILD_TYPE=Debug -DCMAKE_C_COMPILER_WORKS=TRUE -DCMAKE_CXX_COMPILER_WORKS=TRUE
	LIBPB = $(PB_BUILD)/libprotobufd.a
endif
# Keep the SGX protobuf build on C++17 explicitly: without a standard pin,
# this toolchain can default to C++20 and enable destroying-delete paths that
# the SGX libc++ headers in this tree do not provide.
PB_CONFIG += -DCMAKE_CXX_STANDARD=17
ENC_CXXFLAGS = $(patsubst -fpie, -fpic, $(ENCLAVE_CXXFLAGS))
PB_CONFIG += -DCMAKE_CXX_FLAGS="$(ENC_CXXFLAGS)"

# Idempotent fetch/patch/stamp of both submodules via the shared helper's multi-instance mode;
# it defines ensure_patched / apply_patch / check_stale for both (and _pb / _absl for each).
PREP_INSTANCES := pb absl
PREP_SRC_pb := $(PB_DIR)
PREP_PATCH_pb := sgx_protobuf.patch
PREP_PROBE_pb := $(PB_DIR)/CMakeLists.txt
PREP_PATCHED_PROBE_pb := CMakeLists.txt:add_definitions(-DPB_ENABLE_SGX)
# Current protobuf and current patch use Abseil with tag 20250512.1. Its default stamp,
# abseil-cpp/.sgx_patched, is also what the patched protobuf CMake checks before configuring.
PREP_SRC_absl := $(ABSEIL_DIR)
PREP_PATCH_absl := sgx_abseil.patch
PREP_PROBE_absl := $(ABSEIL_DIR)/CMakeLists.txt
PREP_PATCHED_PROBE_absl := absl/base/config.h:PB_ENABLE_SGX
include ../prepare_submodule.mk

# Pin the default goal so reordering targets can't silently change what a bare `make` builds.
.DEFAULT_GOAL := all

.PHONY: all
ifeq ($(BUILD_PROTOC), 1)
all: $(LIBPB) $(PROTOCPB) $(BUILD_DIR)
	$(MAKE) -f Makefile.archivelibrary PB_BUILD=$(PB_BUILD)
	$(Q)$(CP) $(PB_BUILD)/$(DEST_LIBRARY_NAME) $(BUILD_DIR)
	$(Q)$(CP) $(PROTOCPB) $(BUILD_DIR)/sgx_protoc
else
all: $(LIBPB) $(BUILD_DIR)
	$(MAKE) -f Makefile.archivelibrary PB_BUILD=$(PB_BUILD)
	$(Q)$(CP) $(PB_BUILD)/$(DEST_LIBRARY_NAME) $(BUILD_DIR)

endif

$(BUILD_DIR):
	$(Q)$(MKDIR) $@

# Fetch (if needed) and patch both sources without building; the top-level `make preparation`
# calls this, like external/openmp and external/cbor. Honors OFFLINE_BUILD.
.PHONY: preparation
preparation: check_stale apply_patch

# Order-only: the patches rewrite CMakeLists.txt, so every cmake configure below has
# to wait for them, but re-running them must not by itself invalidate a built tree.
$(LIBPB): | ensure_patched
	$(Q)$(MKDIR) $(PB_OUT)
	$(call SAY,GEN,=>,$@)
	$(Q)cmake -S $(abspath $(PB_DIR)) -B $(PB_BUILD) $(PB_CONFIG) -Dprotobuf_BUILD_TESTS=FALSE -DSGX=TRUE && $(MAKE) -C $(PB_BUILD) libprotobuf
# sgx_protoc is a shipped host tool (bin/), so it must carry CET like the other
# host tools; pass the repo CET_FLAGS (compile) and CET_LDFLAGS (link, to force
# the property past the linker's AND-merge). Both are empty on GCC < 8.
# It also carries the deterministic build-id every other untrusted binary gets
# through COMMON_LDFLAGS, which this cmake-driven link never sees.
ifeq ($(BUILD_PROTOC), 1)
$(PROTOCPB): | ensure_patched
	$(Q)$(MKDIR) $(PB_ROOT)
	$(call SAY,GEN,=>,$@)
	$(Q)cmake -S $(abspath $(PB_DIR)) -B $(PB_PROTOC_BUILD) -Dprotobuf_BUILD_TESTS=FALSE -DSGX=FALSE -DCMAKE_SKIP_RPATH=TRUE -DCMAKE_C_FLAGS="$(CET_FLAGS)" -DCMAKE_CXX_FLAGS="$(CET_FLAGS)" -DCMAKE_EXE_LINKER_FLAGS="$(CET_LDFLAGS) $(BUILD_ID_LDFLAGS)" && $(MAKE) -C $(PB_PROTOC_BUILD) protoc
endif

.PHONY: clean_legacy
# One-off: before the per-variant split protobuf built into these in-source trees.
# Paths are literal, never variables, so an overridden build dir cannot widen the delete.
clean_legacy:
	$(Q)$(RM) -rf protobuf_code/final_tlibPB/build protobuf_code/final_protocPB/build

.PHONY: clean
# Drops every flavor's tree at once -- it's all under $(PB_ROOT).
clean: clean_legacy
	$(Q)$(RM) -rf $(PB_ROOT) $(BUILD_DIR)/libsgx_protobuf.a $(BUILD_DIR)/sgx_protoc
	

.PHONY: rebuild
rebuild:
	 $(MAKE) clean
	 $(MAKE) all


