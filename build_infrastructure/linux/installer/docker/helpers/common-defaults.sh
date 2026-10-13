#!/bin/sh
#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

# Shared utilities SOURCED by the docker run scripts (directly by build_and_run_aesm_docker.sh,
# and transitively via helpers/sample-defaults.sh): small docker/group helpers plus optional
# local-artifact staging. The docker build/run invocation stays in each calling script.
#
# Resolved outputs (in the sourcing shell): SGX_VERSION_ARG,
# SGX_OVERRIDE_SDK_INSTALLER_PATH, SGX_OVERRIDE_LOCAL_REPO_TGZ_PATH,
# SGX_OVERRIDE_LOCAL_PACKAGES_TGZ_PATH.
# Provides: sd_die(), trace_run(), sd_tries(), sd_dockerfile(), sd_retry(), compose_cmd(),
# sd_gid(), sd_group_add_flags(), sd_export_gid(), sd_stage_local_artifacts(),
# sd_cleanup_local_artifacts().

# Abort the sourcing script.
sd_die() { printf 'ERROR: %s\n' "$*" >&2; return 1 2>/dev/null || exit 1; }

# Print and run a command (lightweight tracing, no shell xtrace noise).
trace_run() {
    printf '+ %s\n' "$*" >&2
    "$@"
}

# Validate/normalize a "number of tries" value: a positive integer, defaulting to 1 (a single try,
# i.e. no retry). Echoes the sanitized count. Usage: TRIES=$(sd_tries "$1")
sd_tries() {
    case "$1" in
        ''|*[!0-9]*) printf '1' ;;
        0)           printf '1' ;;
        *)           printf '%s' "$1" ;;
    esac
}

# Print the Dockerfile for `docker build -f -`. With SD_BUILTIN_FRONTEND=1 (set by sd_retry) its
# `# syntax=` directive is commented out, so the daemon's built-in frontend parses it instead.
sd_dockerfile() {
    if [ "${SD_BUILTIN_FRONTEND:-0}" = 1 ]; then
        sed '1s/^# *syntax *=/# [built-in frontend fallback] &/' ./Dockerfile
    else
        cat ./Dockerfile
    fi
}

# Run a command with up to $1 total attempts (see sd_tries), returning success on the first that
# succeeds and the last attempt's exit code otherwise. Waits SD_RETRY_BASE_DELAY seconds (default 2)
# between attempts, doubling each time (capped at 30s, with jitter to desync concurrent jobs), so
# transient failures (DinD daemon starting, registry hiccups) get time to recover. Detects BuildKit
# frontend crashes, resets builder state and switches to the built-in frontend (see sd_dockerfile)
# before retry. Set SD_RETRY_BASE_DELAY=0 to disable sleep.
# Wrap each build step individually so only the failed one is retried. Usage:
#   sd_retry "$BUILD_TRIES" build_sample_image
sd_retry() {
    sd_r_tries=$(sd_tries "$1"); shift
    sd_r_n=1
    sd_r_delay="${SD_RETRY_BASE_DELAY:-2}"
    case "$sd_r_delay" in *[!0-9]*) sd_r_delay=2 ;; esac
    [ "$sd_r_delay" -gt 30 ] && sd_r_delay=30
    sd_r_tmperr=$(mktemp 2>/dev/null) || sd_r_tmperr=/tmp/sd_retry_err_$$
    sd_r_tmprc=$(mktemp 2>/dev/null)  || sd_r_tmprc=/tmp/sd_retry_rc_$$
    # No trap here: sd_retry is a function, so a trap would clobber the caller's EXIT/INT/TERM
    # handler (e.g. sd_cleanup_local_artifacts). Both return paths rm the temp files explicitly.
    while : ; do
        # Run live: stdout passes through untouched, stderr is streamed AND tee'd to a file so we can
        # match the BuildKit crash signature. The command runs in the pipe's subshell (fine -- it's an
        # external `docker` invocation); its true exit code is shuttled out via fd4 to a file (a piped
        # command's own $? is tee's), and the `&&/||` capture keeps its failure from tripping `set -e`.
        { { "$@" && echo 0 >&4 || echo "$?" >&4; } 2>&1 1>&3 | tee "$sd_r_tmperr" >&2; } 3>&1 4>"$sd_r_tmprc"
        sd_r_rc=$(cat "$sd_r_tmprc" 2>/dev/null); : "${sd_r_rc:=1}"
        [ "$sd_r_rc" = 0 ] && { rm -f "$sd_r_tmperr" "$sd_r_tmprc"; return 0; }
        [ "$sd_r_n" -ge "$sd_r_tries" ] && { rm -f "$sd_r_tmperr" "$sd_r_tmprc"; return "$sd_r_rc"; }
        # BuildKit frontend crashes are deterministic against a wedged builder, so a plain retry just
        # re-hits it; reset the builder state before the next attempt.
        if grep -qi 'frontend grpc server closed\|failed to solve: .*frontend\|buildkit.*rpc error' "$sd_r_tmperr" 2>/dev/null; then
            echo "WARNING: detected BuildKit frontend failure; resetting builder state..." >&2
            # Targeted prune (exec.cachemount + internal state); fall back to a full prune if the
            # filters are unsupported. Never fatal (older Docker may lack `docker builder`).
            if ! docker builder prune --force --filter type=exec.cachemount --filter type=internal 2>/dev/null; then
                docker builder prune --force 2>/dev/null || true
            fi
            # The `# syntax=` frontend runs in a gateway container that can keep crashing on
            # docker-in-docker. From Engine 23 the built-in frontend parses this Dockerfile (heredocs),
            # so use it for the rest of this script.
            if [ "$(docker version --format '{{.Server.Version}}' 2>/dev/null | cut -d. -f1)" -ge 23 ] 2>/dev/null; then
                echo "WARNING: switching to the daemon's built-in Dockerfile frontend" >&2
                SD_BUILTIN_FRONTEND=1
            fi
        fi
        # Jitter the delay ±25% to desync concurrent jobs (POSIX sh has no $RANDOM; hash $$+attempt).
        # Skip for delay < 2 (too small for the integer arithmetic, or disabled via SD_RETRY_BASE_DELAY=0).
        if [ "$sd_r_delay" -ge 2 ]; then
            sd_r_span=$((sd_r_delay / 2))
            sd_r_jittered=$((sd_r_delay - sd_r_delay / 4 + ($$ + sd_r_n) % sd_r_span))
            [ "$sd_r_jittered" -lt 1 ] && sd_r_jittered=1
        else
            sd_r_jittered="$sd_r_delay"
        fi
        echo "WARNING: attempt $sd_r_n/$sd_r_tries of '$1' failed (rc=$sd_r_rc); retrying in ${sd_r_jittered}s..." >&2
        sleep "$sd_r_jittered"
        sd_r_delay=$((sd_r_delay * 2))
        [ "$sd_r_delay" -gt 30 ] && sd_r_delay=30
        sd_r_n=$((sd_r_n + 1))
    done
}

# Run docker compose, supporting both v2 ("docker compose") and v1 ("docker-compose").
compose_cmd() {
    if docker compose version >/dev/null 2>&1; then
        trace_run docker compose "$@"
    elif docker-compose version >/dev/null 2>&1; then
        trace_run docker-compose "$@"
    else
        echo "ERROR: neither 'docker compose' nor 'docker-compose' is available on PATH." >&2
        return 127
    fi
}

# Echo a host group's numeric GID (empty if the group is absent). The host "sgx"/"sgx_prv" groups
# are created by systemd / Intel packages and their GIDs are not stable across hosts, so callers
# resolve them at run time to map /dev/sgx_* access into the containers.
sd_gid() { getent group "$1" 2>/dev/null | cut -d: -f3; }

# `docker run` form: echo "--group-add <gid>" for each named host group that exists, skipping
# absent ones (a missing group means a world-accessible device node, so no membership needed).
# Usage (unquoted, to word-split into separate flags): docker run $(sd_group_add_flags sgx sgx_prv)
sd_group_add_flags() {
    sd_flags=''
    for sd_g in "$@"; do
        sd_v=$(sd_gid "$sd_g")
        [ -n "$sd_v" ] && sd_flags="$sd_flags --group-add $sd_v"
    done
    printf '%s' "${sd_flags# }"
}

# docker compose form (symmetric to sd_group_add_flags): resolve a host group's GID into a named,
# exported env var that the compose yml references in group_add (the yml supplies the nogroup
# fallback when the var is empty). Usage: sd_export_gid SGX_GID sgx
sd_export_gid() {
    sd_val=$(sd_gid "$2")
    eval "$1=\$sd_val"
    export "$1"
}

# --- Optional release pin ----------------------------------------------------------------------
# SGX_VERSION pins the whole stack to one 01.org release; empty = rolling 'latest'. See README.md.
case "$SGX_VERSION" in
    *[!0-9.]*|.*|*.|*..*) sd_die "invalid SGX_VERSION='$SGX_VERSION' (expected digits and dots, e.g. 2.29)" || return $? ;;
esac
SGX_VERSION_ARG=${SGX_VERSION:+--build-arg SGX_VERSION=$SGX_VERSION}

# --- Optional local SDK/repo artifacts ---------------------------------------------------------
# Host paths to override / augment the live 01.org sources; empty keeps the 01.org default:
#   SGX_OVERRIDE_SDK_INSTALLER_PATH       -- an SDK installer .bin (replaces the downloaded SDK)
#   SGX_OVERRIDE_LOCAL_REPO_TGZ_PATH      -- a sgx_debian_local_repo.tgz (full apt repo; replaces 01.org)
#   SGX_OVERRIDE_LOCAL_PACKAGES_TGZ_PATH  -- a FLAT bundle of loose .deb files, layered local-first on
#                                            top of whichever repo is active (see Dockerfile [1.5])
SGX_OVERRIDE_SDK_INSTALLER_PATH="${SGX_OVERRIDE_SDK_INSTALLER_PATH:-}"
SGX_OVERRIDE_LOCAL_REPO_TGZ_PATH="${SGX_OVERRIDE_LOCAL_REPO_TGZ_PATH:-}"
SGX_OVERRIDE_LOCAL_PACKAGES_TGZ_PATH="${SGX_OVERRIDE_LOCAL_PACKAGES_TGZ_PATH:-}"

# Stage the optional local artifacts into _sgx_local_artifacts/ (tracked dir with a .keep sentinel)
# for the Dockerfile COPY. Clear stale files first, then copy. Call once knobs are validated.
sd_stage_local_artifacts() {
    mkdir -p ./_sgx_local_artifacts
    find ./_sgx_local_artifacts -not -name '.keep' -not -type d -delete 2>/dev/null || true
    [ -n "$SGX_OVERRIDE_LOCAL_REPO_TGZ_PATH" ]     && cp -- "$SGX_OVERRIDE_LOCAL_REPO_TGZ_PATH"     ./_sgx_local_artifacts/repo.tgz
    [ -n "$SGX_OVERRIDE_SDK_INSTALLER_PATH" ]      && cp -- "$SGX_OVERRIDE_SDK_INSTALLER_PATH"      ./_sgx_local_artifacts/sdk_installer.bin
    [ -n "$SGX_OVERRIDE_LOCAL_PACKAGES_TGZ_PATH" ] && cp -- "$SGX_OVERRIDE_LOCAL_PACKAGES_TGZ_PATH" ./_sgx_local_artifacts/packages.tgz
    return 0
}

# Remove staged artifacts on exit (register via: trap 'sd_cleanup_local_artifacts' EXIT INT TERM).
sd_cleanup_local_artifacts() {
    find ./_sgx_local_artifacts -not -name '.keep' -not -type d -delete 2>/dev/null || true
}
