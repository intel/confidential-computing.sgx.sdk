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
# their own CBOR_OUT to this same ./build).
CBOR_OUT ?= ./build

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
SGX_CBOR_CONFIG += -DCMAKE_C_ENCLAVE_FLAGS="$(ENCLAVE_CFLAGS)"        # enclave CFLAGS the patch folds into CMAKE_C_FLAGS; carries the LVI -B$(BINUTILS_DIR)/-Wa,-mlfence-* mitigation for the C driver's assembler
# No SGX_PROGRAM_SEARCH_PATH/CMAKE_PROGRAM_PATH: mitigated as/ld reach the C driver via -B above; only needed if libcbor gains an ASM/NASM language (direct find_program).
SGX_CBOR_CONFIG += -DSGX_CBOR_TLIBC_INC=$(abspath $(COMMON_DIR)/inc/tlibc)   # tlibc headers for the freestanding build
SGX_CBOR_CONFIG += -DSGX_CBOR_COMMON_INC=$(abspath $(COMMON_DIR)/inc)        # SGX common headers


# OFFLINE_BUILD=1 forbids network fetches (clone / submodule update); local patch
# steps still run. Default 0 is fully automatic.
OFFLINE_BUILD ?= 0

# PREPARATION_FORCE_PATCH=1 is the only path that discards local changes: reset
# $(CBOR_SRC) and re-apply. Otherwise patching refuses rather than destroy work.
PREPARATION_FORCE_PATCH ?= 0

# Lock file for the shared prepare/patch steps across parallel flavor builds (see CBOR_LOCK_PREAMBLE).
CBOR_PREPARE_LOCK = $(abspath ./.sgx_prepare.lock)

# The full stamp id apply_patch records: "<patch> <sha256> <rev>" (rev = libcbor git HEAD,
# or 'unknown' off-git). Reconstructing it here lets the gate below match the writer exactly.
STAMP_EXPECTED := $(SGX_CBOR_PATCH) $(shell sha256sum $(SGX_CBOR_PATCH) 2>/dev/null | cut -d' ' -f1) $(shell git -C $(CBOR_SRC) rev-parse HEAD 2>/dev/null || echo unknown)

# 1 when the stamp exists AND matches the current patch sha256 AND libcbor rev; empty if
# missing or stale (edited patch or a bumped libcbor rev both invalidate it).
STAMP_CURRENT := $(shell test -f $(SGX_CBOR_STAMP) && \
	[ "$$(cat $(SGX_CBOR_STAMP) 2>/dev/null)" = "$(STAMP_EXPECTED)" ] && echo 1)

# Parse-time gates: prepare_code if source absent; apply_patch if unpatched, stamp sha/rev
# stale (an edited patch is caught by a bare `make`), or forced. Both empty on a normal rebuild.
CHECK_SOURCE :=
NEED_PATCH :=
ifeq ("$(wildcard $(CBOR_SRC_PROBE))", "")
	CHECK_SOURCE := prepare_code
	NEED_PATCH := apply_patch
else ifneq ($(STAMP_CURRENT),1)
	NEED_PATCH := apply_patch
endif
ifeq ($(PREPARATION_FORCE_PATCH),1)
	NEED_PATCH := apply_patch
endif

# Pin the default goal so reordering targets can't silently change what a bare `make` builds.
.DEFAULT_GOAL := all

.PHONY: all preparation prepare_code check_stale apply_patch cbor_trusted cbor_untrusted

all: check_stale $(CHECK_SOURCE) $(NEED_PATCH) cbor_trusted cbor_untrusted
	@if test -f $(RAW_LIBCBOR) && test -f $(SGX_LIBCBOR); then \
		echo "cbor build complete"; \
	else \
		echo "ERROR: cbor build finished but expected archives are missing:"; \
		test -f $(RAW_LIBCBOR) || echo "       $(RAW_LIBCBOR)"; \
		test -f $(SGX_LIBCBOR) || echo "       $(SGX_LIBCBOR)"; \
		false; \
	fi

# Fetch (if needed) and patch the source without building. Honors OFFLINE_BUILD.
preparation: check_stale apply_patch

# flock serializes the shared prep steps across the parallel per-flavor make processes;
# separate invocations need an OS-level lock (within one, the $(NEED_PATCH) edges order it).
# Missing flock: warn, continue unlocked.
CBOR_LOCK_PREAMBLE = \
	lock_file="$(CBOR_PREPARE_LOCK)"; \
	if command -v flock >/dev/null 2>&1; then \
		exec 9>"$$lock_file"; flock 9; \
	else \
		echo "WARNING: 'flock' not found; continuing without a CBOR preparation lock (OK for single-threaded 'make preparation'; install util-linux for parallel-safe builds)."; \
	fi

# OFFLINE_BUILD=1: refuse network fetch; only prepare_code (submodule update / clone)
# needs the network, so it's the only guarded step.
CBOR_OFFLINE_GUARD = \
	if [ "$(OFFLINE_BUILD)" = "1" ]; then \
		echo "ERROR: OFFLINE_BUILD=1 but external/cbor/$(CBOR_SRC) is missing, and fetching it needs network access."; \
		echo "       Provide the $(CBOR_SRC) source out-of-band (the patch step then runs offline),"; \
		echo "       or run the top-level 'make preparation' with OFFLINE_BUILD=0 to fetch it automatically."; \
		exit 1; \
	fi

# Fetch when absent: in a superproject `git submodule update -f` checks out the pinned
# commit; standalone, clone the tag. Drift of a present tree is left to check_stale.
prepare_code:
	@$(CBOR_OFFLINE_GUARD); \
	$(CBOR_LOCK_PREAMBLE); \
	if [ -f $(CBOR_SRC_PROBE) ]; then \
		echo "$(CBOR_SRC) already present (a parallel build fetched it); skipping fetch."; exit 0; \
	fi; \
	if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then \
		git submodule update -f --init --recursive -- $(CBOR_SRC); \
	else \
		rm -rf $(CBOR_SRC) && git clone -b v0.10.2 https://github.com/PJK/libcbor.git --depth 1 $(CBOR_SRC); \
	fi

# Non-fatal drift check: warn when the checkout is off the pinned gitlink ('+' from
# `git submodule status`). The patch never moves HEAD, so no false positive.
check_stale:
	@if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then \
		case "$$(git submodule status -- $(CBOR_SRC) 2>/dev/null)" in \
			'+'*) echo "WARNING: $(CBOR_SRC) is not at the pinned commit (superproject gitlink); run 'git submodule update --init -- external/cbor/$(CBOR_SRC)' to sync, or commit the new pin." ;; \
		esac; \
	fi

# Apply the patch in place, safe by default (never discards local work unless
# PREPARATION_FORCE_PATCH=1). Decision order:
#   force=1                -> reset tree, apply, stamp
#   stamp matches          -> already patched; skip
#   patch reverses cleanly -> already applied, stamp lost; rewrite stamp
#   patch applies cleanly  -> apply, stamp
#   otherwise              -> refuse (local changes / stale patch)
apply_patch: $(CHECK_SOURCE)
	@$(CBOR_LOCK_PREAMBLE); \
	patch_hash="$$(sha256sum $(SGX_CBOR_PATCH) | cut -d' ' -f1)"; \
	src_rev="$$(git -C $(CBOR_SRC) rev-parse HEAD 2>/dev/null || echo unknown)"; \
	patch_id="$(SGX_CBOR_PATCH) $$patch_hash $$src_rev"; \
	stamp="$(SGX_CBOR_STAMP)"; \
	if [ "$(PREPARATION_FORCE_PATCH)" = "1" ]; then \
		echo "PREPARATION_FORCE_PATCH=1: resetting $(CBOR_SRC) and re-applying $(SGX_CBOR_PATCH)."; \
		git -C $(CBOR_SRC) checkout -f -- . && \
		git -C $(CBOR_SRC) apply ../$(SGX_CBOR_PATCH) && \
		echo "$$patch_id" > $$stamp; exit $$?; \
	fi; \
	if [ -f $$stamp ] && [ "$$(cat $$stamp 2>/dev/null)" = "$$patch_id" ]; then \
		echo "$(CBOR_SRC) already patched ($$patch_id); skipping."; exit 0; \
	fi; \
	if git -C $(CBOR_SRC) apply -R --check ../$(SGX_CBOR_PATCH) >/dev/null 2>&1; then \
		echo "$(CBOR_SRC) already carries $(SGX_CBOR_PATCH); refreshing stamp ($$patch_id)."; \
		echo "$$patch_id" > $$stamp; exit 0; \
	fi; \
	if git -C $(CBOR_SRC) apply --check ../$(SGX_CBOR_PATCH) >/dev/null 2>&1; then \
		git -C $(CBOR_SRC) apply ../$(SGX_CBOR_PATCH) && echo "$$patch_id" > $$stamp; exit $$?; \
	fi; \
	echo "ERROR: $(CBOR_SRC) will not take $(SGX_CBOR_PATCH) cleanly (local changes, or a"; \
	echo "       stale/edited patch). Refusing to discard anything. Commit or stash your"; \
	echo "       changes in external/cbor/$(CBOR_SRC), or re-run with PREPARATION_FORCE_PATCH=1"; \
	echo "       to reset $(CBOR_SRC) and re-apply the patch."; \
	exit 1

# $(NEED_PATCH) is empty once stamped, else apply_patch (which pulls prepare_code) — the
# edge forcing patch/fetch before either domain configures under `make -j`. cmake -B
# makes the build dir itself.
cbor_untrusted: $(NEED_PATCH)
	@echo "GEN  =>  $(RAW_LIBCBOR)"
# No -DSGX_TRUSTED_CBOR => the patch's enclave block stays inert => pristine libcbor.
	@cmake -S $(abspath $(CBOR_SRC)) -B $(CBOR_BUILD) $(CBOR_CONFIG) -DCMAKE_INSTALL_PREFIX=$(abspath $(CBOR_DIR))
	@$(MAKE) -C $(CBOR_BUILD)
	@$(MAKE) -C $(CBOR_BUILD) install

cbor_trusted: $(NEED_PATCH)
	@echo "GEN  =>  $(SGX_LIBCBOR)"
# The patch sets OUTPUT_NAME=sgx_cbor under SGX_TRUSTED_CBOR, so this installs libsgx_cbor.a directly.
	@cmake -S $(abspath $(CBOR_SRC)) -B $(SGX_CBOR_BUILD) $(SGX_CBOR_CONFIG) -DCMAKE_INSTALL_PREFIX=$(abspath $(SGX_CBOR_DIR))
	@$(MAKE) -C $(SGX_CBOR_BUILD)
	@$(MAKE) -C $(SGX_CBOR_BUILD) install

.PHONY: clean
clean:
	rm -fr $(CBOR_OUT)

# distclean = clean + revert source to pristine (discard patch + stamp, back to the pinned
# commit). Destructive like PREPARATION_FORCE_PATCH: resets the tree, losing local edits.
.PHONY: distclean
distclean: clean
	@echo "distclean: reverting $(CBOR_SRC) to pristine and removing the patch stamp."
	@if git -C $(CBOR_SRC) rev-parse --is-inside-work-tree >/dev/null 2>&1; then \
		git -C $(CBOR_SRC) checkout -f -- .; \
	fi
	@rm -f $(SGX_CBOR_STAMP)

.PHONY: rebuild
rebuild:
	$(MAKE) clean
	$(MAKE) all
