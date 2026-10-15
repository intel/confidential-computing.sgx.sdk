#
# Copyright(c) 2011-2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause
#

# One patched libcbor source built twice out-of-source: libcbor.a (untrusted) and
# libsgx_cbor.a (trusted, -DSGX_TRUSTED_CBOR=ON). The in-place patch is gated on that
# flag so the untrusted configure stays pristine.


include ../../buildenv.mk

# The patched libcbor source tree; superproject gitlink pins the commit (also the
# fallback clone ref in prepare_code).
CBOR_SRC = libcbor
# A source file whose presence means the tree is checked out (gates prepare_code).
CBOR_SRC_PROBE = $(CBOR_SRC)/src/cbor.h
SGX_CBOR_PATCH = sgx_cbor.patch
# Patch marker inside the submodule; content "<patch> <sha256> <rev>" gates "already
# patched?" and forces re-apply when the patch or rev changes.
SGX_CBOR_STAMP = $(CBOR_SRC)/.sgx_patched

# Root for all generated output; override to relocate (ttls/utls consumers default
# their own CBOR_OUT to this same tree). $(CBOR_ROOT) holds one subtree per LVI flavor
# (BUILD_VARIANT = linux / linuxLOAD / linuxCF) so each CVE-2020-0551 mitigation pass
# keeps its own libs and the LOAD/CF/default builds coexist without a clean in between.
CBOR_ROOT = ./build
CBOR_OUT = $(CBOR_ROOT)/$(BUILD_VARIANT)

# Install trees, one per trust domain (populated by `make install`), under $(CBOR_OUT).
CBOR_DIR = $(CBOR_OUT)/untrusted
SGX_CBOR_DIR = $(CBOR_OUT)/trusted
RAW_LIBCBOR = $(CBOR_DIR)/lib/libcbor.a
SGX_LIBCBOR = $(SGX_CBOR_DIR)/lib/libsgx_cbor.a

# Out-of-source CMake build dirs; both configure the SAME $(CBOR_SRC) tree.
CBOR_BUILD = $(CBOR_OUT)/cmake-untrusted
SGX_CBOR_BUILD = $(CBOR_OUT)/cmake-trusted

# CMake flags shared by both trust domains (SGX_CBOR_CONFIG extends this below).
CBOR_CONFIG  = -DCMAKE_BUILD_TYPE=$(if $(DEBUG),Debug,Release)  # DEBUG normalized in buildenv.mk (defined/empty): set => Debug (-g -O0), else Release
CBOR_CONFIG += -DWITH_EXAMPLES=OFF                              # skip libcbor's example programs
CBOR_CONFIG += -DCMAKE_POLICY_VERSION_MINIMUM=3.5               # lets cmake>=4.0 configure libcbor <v0.13.0 (cmake_minimum 3.0); cmake<3.31 ignores it (harmless unused-var warning). Drop after upgrading libcbor.
CBOR_CONFIG += -DCMAKE_INSTALL_LIBDIR=lib                       # install to lib/ (not lib64) so consumers' fixed -L.../lib matches on every distro
CBOR_CONFIG += -DSANITIZE=$(if $(CBOR_SANITIZE),ON,OFF)         # DEBUG-only (libcbor ignores in Release); off unless host build opts in: DEBUG=1 CBOR_SANITIZE=1 (then add -fsanitize=address to host App_C/Cpp_Flags + link flags)

# Trusted build extends CBOR_CONFIG with the enclave toolchain and the patch's inputs.
SGX_CBOR_CONFIG  = $(CBOR_CONFIG)
SGX_CBOR_CONFIG += -DSANITIZE=OFF                                     # enclave is never sanitized (this later -D wins over the inherited one)
SGX_CBOR_CONFIG += -DSGX_TRUSTED_CBOR=ON                              # opt into the patch's enclave-only block
SGX_CBOR_CONFIG += -DCBOR_PRETTY_PRINTER=OFF                          # stdio-based describe isn't usable in-enclave
SGX_CBOR_CONFIG += -DCMAKE_C_ENCLAVE_FLAGS="$(ENCLAVE_CFLAGS)"        # enclave CFLAGS the patch folds into CMAKE_C_FLAGS
SGX_CBOR_CONFIG += -DSGX_CBOR_TLIBC_INC=$(abspath $(COMMON_DIR)/inc/tlibc)   # tlibc headers for the freestanding build
SGX_CBOR_CONFIG += -DSGX_CBOR_COMMON_INC=$(abspath $(COMMON_DIR)/inc)        # SGX common headers


# Idempotent fetch/patch/stamp via the shared BKM: set inputs, include it (it defines
# CHECK_SOURCE/NEED_PATCH and prepare_code / check_stale / apply_patch). The flock lock is on
# by default, which cbor needs (ttls + utls patch libcbor concurrently under `make -j`).
PREP_SRC := $(CBOR_SRC)
PREP_PATCH := $(SGX_CBOR_PATCH)
PREP_PROBE := $(CBOR_SRC_PROBE)
PREP_CLONE_URL := https://github.com/PJK/libcbor.git
PREP_CLONE_REF := v0.10.2
# Opt-in "<file>:<marker>": a marker the patch adds to a TRACKED file, so a stamp left behind
# by a reverted checkout does not pass as "patched".
PREP_PATCHED_PROBE := src/CMakeLists.txt:SGX_TRUSTED_CBOR
include ../prepare_submodule.mk

# Pin the default goal so reordering targets can't silently change what a bare `make` builds.
.DEFAULT_GOAL := all

.PHONY: all preparation cbor_trusted cbor_untrusted

all: check_stale $(CHECK_SOURCE) $(NEED_PATCH) cbor_trusted cbor_untrusted
	$(Q)if test -f $(RAW_LIBCBOR) && test -f $(SGX_LIBCBOR); then \
		echo "cbor build complete"; \
	else \
		echo "ERROR: cbor build finished but expected archives are missing:"; \
		test -f $(RAW_LIBCBOR) || echo "       $(RAW_LIBCBOR)"; \
		test -f $(SGX_LIBCBOR) || echo "       $(SGX_LIBCBOR)"; \
		false; \
	fi

# Fetch (if needed) and patch the source without building. Honors OFFLINE_BUILD.
preparation: check_stale apply_patch

# libcbor inputs: src/ plus the top-level CMake files (tests/examples are off). The
# trusted build also compiles against the SGX headers under $(COMMON_DIR)/inc.
CBOR_INPUTS_FIND = find $(CBOR_SRC)/src $(CBOR_SRC)/CMakeModules $(CBOR_SRC)/CMakeLists.txt -type f 2>/dev/null
SGX_CBOR_INPUTS_FIND = $(CBOR_INPUTS_FIND); find $(COMMON_DIR)/inc -type f -name '*.h' 2>/dev/null
# Parse-time mtime prerequisites. Empty on a (re)patching run: it rebuilds anyway
# (apply_patch is phony) and may delete a listed file, which make would reject.
cbor_inputs = $(if $(NEED_PATCH),,$(shell $(1)))

# Stamp of flags + input list, rewritten only on change: catches what mtimes miss (a
# changed cmake flag, an added or deleted input). Sampled after patching.
cbor_stamp = $(1)/.sgx_config
# $(1) stamp, $(2) cmake flags, $(3) input-list command.
cbor_write_stamp = new="$$(printf '%s\n' '$(subst ','\'',$(strip $(2)))'; { $(3); } | LC_ALL=C sort)"; \
	[ "$$(cat $(1) 2>/dev/null)" = "$$new" ] || printf '%s\n' "$$new" > $(1)

# A file in cmake's install manifest gone missing (or no manifest) forces a reinstall.
cbor_manifest = $(shell cat $(1)/install_manifest.txt 2>/dev/null)
cbor_install_incomplete = $(if $(call cbor_manifest,$(1)),$(filter-out $(wildcard $(call cbor_manifest,$(1))),$(call cbor_manifest,$(1))),missing)

# $(1) build dir, $(2) cmake flags, $(3) install prefix, $(4) input-list command.
# Locked: ttls and utls reach here from separate sub-makes. Re-stamping under the lock
# keeps the stamp true to this build when differently-flagged runs race. touch: install
# keeps cmake's whole-second mtime, which can trail an input edited in that second.
cbor_build = $(Q)$(PREP_LOCK_PREAMBLE); \
	cmake -S $(abspath $(CBOR_SRC)) -B $(1) $(2) -DCMAKE_INSTALL_PREFIX=$(abspath $(3)) && \
	$(MAKE) -C $(1) && $(MAKE) -C $(1) install && \
	{ $(call cbor_write_stamp,$(call cbor_stamp,$(1)),$(2),$(4)); } && touch $@

.PHONY: cbor_force
cbor_force:

$(call cbor_stamp,$(CBOR_BUILD)): $(NEED_PATCH) cbor_force
	$(Q)mkdir -p $(@D); $(call cbor_write_stamp,$@,$(CBOR_CONFIG),$(CBOR_INPUTS_FIND))

$(call cbor_stamp,$(SGX_CBOR_BUILD)): $(NEED_PATCH) cbor_force
	$(Q)mkdir -p $(@D); $(call cbor_write_stamp,$@,$(SGX_CBOR_CONFIG),$(SGX_CBOR_INPUTS_FIND))

# Real file targets, so callers need no existence check. $(NEED_PATCH) (empty once
# stamped) orders fetch/patch before either domain configures under `make -j`.
$(RAW_LIBCBOR): $(NEED_PATCH) $(call cbor_inputs,$(CBOR_INPUTS_FIND)) $(call cbor_stamp,$(CBOR_BUILD)) $(if $(call cbor_install_incomplete,$(CBOR_BUILD)),cbor_force)
	$(call SAY,GEN,=>,$@)
# No -DSGX_TRUSTED_CBOR => the patch's enclave block stays inert => pristine libcbor.
	$(call cbor_build,$(CBOR_BUILD),$(CBOR_CONFIG),$(CBOR_DIR),$(CBOR_INPUTS_FIND))

$(SGX_LIBCBOR): $(NEED_PATCH) $(call cbor_inputs,$(SGX_CBOR_INPUTS_FIND)) $(call cbor_stamp,$(SGX_CBOR_BUILD)) $(if $(call cbor_install_incomplete,$(SGX_CBOR_BUILD)),cbor_force)
	$(call SAY,GEN,=>,$@)
# The patch sets OUTPUT_NAME=sgx_cbor under SGX_TRUSTED_CBOR, so this installs libsgx_cbor.a directly.
	$(call cbor_build,$(SGX_CBOR_BUILD),$(SGX_CBOR_CONFIG),$(SGX_CBOR_DIR),$(SGX_CBOR_INPUTS_FIND))

cbor_untrusted: $(RAW_LIBCBOR)

cbor_trusted: $(SGX_LIBCBOR)

.PHONY: clean_legacy
# One-off: before the per-variant split these trees sat directly under build/.
# Paths are literal, never variables, so an overridden build dir cannot widen the delete.
clean_legacy:
	$(Q)rm -fr build/untrusted build/trusted build/cmake-untrusted build/cmake-trusted

# Drops every flavor's tree, not just the one this pass configured. Names the
# variants instead of removing $(CBOR_ROOT); the root goes only once it is empty.
.PHONY: clean
clean: clean_legacy
	$(Q)rm -fr $(addprefix $(CBOR_ROOT)/,$(SGX_BUILD_VARIANTS))
	$(Q)rmdir --ignore-fail-on-non-empty $(CBOR_ROOT) 2>/dev/null || true

# distclean = clean + revert source to pristine (discard patch + stamp, back to the pinned
# commit). Destructive like PREPARATION_FORCE_PATCH: resets the tree, losing local edits.
.PHONY: distclean
distclean: clean
	@echo "distclean: reverting $(CBOR_SRC) to pristine and removing the patch stamp."
	$(Q)if git -C $(CBOR_SRC) rev-parse --is-inside-work-tree >/dev/null 2>&1; then \
		git -C $(CBOR_SRC) checkout -f -- .; \
	fi
	$(Q)rm -f $(SGX_CBOR_STAMP)

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all
