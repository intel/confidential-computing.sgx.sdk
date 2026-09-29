#
# Copyright(c) 2011-2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause
#

# Idempotent fetch->patch->stamp for one patched external submodule: fetch at the pinned
# gitlink, patch in place once, stamp so re-runs are no-ops; an edited patch or bumped rev
# re-applies safely. Set the PREP_* inputs, then include; this defines the parse-time gates
# CHECK_SOURCE / NEED_PATCH and the prepare_code / check_stale / apply_patch targets, which the
# including Makefile wires into its own build (e.g. `all: check_stale $(CHECK_SOURCE) $(NEED_PATCH) <build>`).
#
# One patched submodule per Makefile (cbor, openmp, libcxxrt). A multi-submodule consumer
# (protobuf: protobuf_code + abseil-cpp) would need per-instance target names; not done here.
#
# Required:
#   PREP_SRC            submodule dir (patch applied inside it as ../$(PREP_PATCH))
#   PREP_PATCH          patch file in this dir
#   PREP_PROBE          pristine file gating the fetch
# Optional:
#   PREP_STAMP          patch marker (default $(PREP_SRC)/.sgx_patched)
#   PREP_SUBMODULE_PATH repo-root path for messages (deduced from git otherwise)
#   PREP_CLONE_URL      standalone clone fallback outside a git work tree; without it a
#                       missing source hard-fails
#   PREP_CLONE_REF      branch/tag for that clone (optional)
#   PREP_USE_LOCK       1 to flock the prep (default 1; set 0 to skip)
#   PREP_LOCK_FILE      lock path when PREP_USE_LOCK=1

PREP_STAMP ?= $(PREP_SRC)/.sgx_patched
PREP_USE_LOCK ?= 1
PREP_LOCK_FILE ?= $(abspath ./.sgx_prepare.lock)
# repo-root path to the submodule, for messages; deduced from the current git prefix if unset.
PREP_SUBMODULE_PATH ?= $(shell git rev-parse --show-prefix 2>/dev/null)$(PREP_SRC)

# OFFLINE_BUILD=1 forbids network fetch; local patch steps still run.
OFFLINE_BUILD ?= 0
# PREPARATION_FORCE_PATCH=1: reset $(PREP_SRC) and re-apply (the only path that discards work).
PREPARATION_FORCE_PATCH ?= 0

# Stamp id apply_patch writes: "<patch> <sha256> <rev>" (rev = submodule HEAD, else unknown);
# rebuilt here so the gate matches the writer exactly.
STAMP_EXPECTED := $(PREP_PATCH) $(shell sha256sum $(PREP_PATCH) 2>/dev/null | cut -d' ' -f1) $(shell git -C $(PREP_SRC) rev-parse HEAD 2>/dev/null || echo unknown)

# 1 iff the stamp exists and matches the current patch sha + rev; empty if missing/stale.
STAMP_CURRENT := $(shell test -f $(PREP_STAMP) && \
	[ "$$(cat $(PREP_STAMP) 2>/dev/null)" = "$(STAMP_EXPECTED)" ] && echo 1)

# Gates: fetch if source absent; patch if unstamped, stale, or forced. Both empty on rebuild.
CHECK_SOURCE :=
NEED_PATCH :=
ifeq ("$(wildcard $(PREP_PROBE))", "")
	CHECK_SOURCE := prepare_code
	NEED_PATCH := apply_patch
else ifneq ($(STAMP_CURRENT),1)
	NEED_PATCH := apply_patch
endif
ifeq ($(PREPARATION_FORCE_PATCH),1)
	NEED_PATCH := apply_patch
endif

# flock serializes prep across parallel make processes patching the same tree (default on;
# set PREP_USE_LOCK=0 to skip). Missing flock: warn, continue. Off => shell no-op (`:`).
ifeq ($(PREP_USE_LOCK),1)
PREP_LOCK_PREAMBLE = \
	lock_file="$(PREP_LOCK_FILE)"; \
	if command -v flock >/dev/null 2>&1; then \
		exec 9>"$$lock_file"; flock 9; \
	else \
		echo "WARNING: 'flock' not found; continuing without a preparation lock for $(PREP_SRC) (OK for single-threaded 'make preparation'; install util-linux for parallel-safe builds)."; \
	fi
else
PREP_LOCK_PREAMBLE = :
endif

# OFFLINE_BUILD=1 guard for the only networked step (prepare_code's fetch).
PREP_OFFLINE_GUARD = \
	if [ "$(OFFLINE_BUILD)" = "1" ]; then \
		echo "ERROR: OFFLINE_BUILD=1 but $(PREP_SUBMODULE_PATH) is missing, and fetching it needs network access."; \
		echo "       Provide the $(PREP_SRC) source out-of-band (the patch step then runs offline),"; \
		echo "       or run the top-level 'make preparation' with OFFLINE_BUILD=0 to fetch it automatically."; \
		exit 1; \
	fi

.PHONY: prepare_code check_stale apply_patch

# Fetch when absent: submodule update -f in a git work tree, else clone PREP_CLONE_URL if set,
# else hard-fail. Drift of a present tree is left to check_stale.
prepare_code:
	@$(PREP_OFFLINE_GUARD); \
	$(PREP_LOCK_PREAMBLE); \
	if [ -f $(PREP_PROBE) ]; then \
		echo "$(PREP_SRC) already present (a parallel build fetched it); skipping fetch."; exit 0; \
	fi; \
	if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then \
		git submodule update -f --init --recursive -- $(PREP_SRC); \
	elif [ -n "$(PREP_CLONE_URL)" ]; then \
		rm -rf $(PREP_SRC) && git clone --depth 1 $(if $(PREP_CLONE_REF),-b $(PREP_CLONE_REF)) $(PREP_CLONE_URL) $(PREP_SRC); \
	else \
		echo "ERROR: $(PREP_SUBMODULE_PATH) is missing, not in a git work tree, and no PREP_CLONE_URL is set to fetch it."; \
		exit 1; \
	fi

# Warn (non-fatal) when the checkout is off the pinned gitlink ('+' in submodule status).
check_stale:
	@if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then \
		case "$$(git submodule status -- $(PREP_SRC) 2>/dev/null)" in \
			'+'*) echo "WARNING: $(PREP_SRC) is not at the pinned commit (superproject gitlink); run 'git submodule update --init -- $(PREP_SUBMODULE_PATH)' to sync, or commit the new pin." ;; \
		esac; \
	fi

# Apply in place, safe by default (never discards work unless PREPARATION_FORCE_PATCH=1):
#   force=1                -> reset (tracked + untracked), apply, stamp
#   stamp matches          -> already patched; skip
#   patch reverses cleanly -> already applied, stamp lost; rewrite stamp
#   patch applies cleanly  -> apply, stamp
#   otherwise              -> refuse (local changes / stale patch)
apply_patch: $(CHECK_SOURCE)
	@$(PREP_LOCK_PREAMBLE); \
	patch_hash="$$(sha256sum $(PREP_PATCH) | cut -d' ' -f1)"; \
	src_rev="$$(git -C $(PREP_SRC) rev-parse HEAD 2>/dev/null || echo unknown)"; \
	patch_id="$(PREP_PATCH) $$patch_hash $$src_rev"; \
	stamp="$(PREP_STAMP)"; \
	if [ "$(PREPARATION_FORCE_PATCH)" = "1" ]; then \
		echo "PREPARATION_FORCE_PATCH=1: resetting $(PREP_SRC) and re-applying $(PREP_PATCH)."; \
		git -C $(PREP_SRC) checkout -f -- . && \
		git -C $(PREP_SRC) clean -fdq -- . && \
		git -C $(PREP_SRC) apply ../$(PREP_PATCH) && \
		echo "$$patch_id" > $$stamp; exit $$?; \
	fi; \
	if [ -f $$stamp ] && [ "$$(cat $$stamp 2>/dev/null)" = "$$patch_id" ]; then \
		echo "$(PREP_SRC) already patched ($$patch_id); skipping."; exit 0; \
	fi; \
	if git -C $(PREP_SRC) apply -R --check ../$(PREP_PATCH) >/dev/null 2>&1; then \
		echo "$(PREP_SRC) already carries $(PREP_PATCH); refreshing stamp ($$patch_id)."; \
		echo "$$patch_id" > $$stamp; exit 0; \
	fi; \
	if git -C $(PREP_SRC) apply --check ../$(PREP_PATCH) >/dev/null 2>&1; then \
		git -C $(PREP_SRC) apply ../$(PREP_PATCH) && echo "$$patch_id" > $$stamp; exit $$?; \
	fi; \
	echo "ERROR: $(PREP_SRC) will not take $(PREP_PATCH) cleanly (local changes, or a"; \
	echo "       stale/edited patch). Refusing to discard anything. Commit or stash your"; \
	echo "       changes in $(PREP_SUBMODULE_PATH), or re-run with PREPARATION_FORCE_PATCH=1"; \
	echo "       to reset $(PREP_SRC) and re-apply the patch."; \
	exit 1
