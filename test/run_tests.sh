#!/usr/bin/env bash
#
# Copyright (C) 2026 Intel Corporation. All rights reserved.
#
# SPDX-License-Identifier: BSD-3-Clause
#

#
# Build and run every functional test under test/ against an installed SDK, in
# simulation mode. No SGX hardware and no Docker required.
#
# Usage:
#   source <sdk>/environment            # so SGX_SDK points at the install prefix
#   test/run_tests.sh
# or:
#   SGX_SDK=/opt/intel/sgxsdk test/run_tests.sh
#
# Env knobs:
#   SGX_SDK     install prefix (default /opt/intel/sgxsdk)
#   SGX_MODE    SIM (default) or HW
#   RUN_TIMEOUT per-test wall-clock cap in seconds (default 120)
#
# Behavior:
#   - Every test is always built and run; a failure never stops the run.
#   - Under GitHub Actions each test's build+run output is wrapped in a
#     collapsible ::group:: log block, and a Markdown pass/fail table is written
#     to the job summary ($GITHUB_STEP_SUMMARY).
#   - A per-test summary is always printed at the end.
#
# Exit code: 0 if every test passed, 1 otherwise.

set -uo pipefail

SGX_SDK="${SGX_SDK:-/opt/intel/sgxsdk}"
SGX_MODE="${SGX_MODE:-SIM}"
RUN_TIMEOUT="${RUN_TIMEOUT:-120}"

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Collapsible log blocks: emit GitHub Actions ::group::/::endgroup:: workflow
# commands only when running under Actions, so local runs stay readable.
if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
    group_start() { printf '::group::%s\n' "$1"; }
    group_end()   { printf '::endgroup::\n'; }
else
    group_start() { printf '==== %s ====\n' "$1"; }
    group_end()   { :; }
fi

if [ ! -r "$SGX_SDK/buildenv.mk" ]; then
    echo "ERROR: no SDK at SGX_SDK='$SGX_SDK' (missing buildenv.mk)." >&2
    echo "       source <sdk>/environment or pass SGX_SDK=<prefix>." >&2
    exit 1
fi

export SGX_SDK SGX_MODE
# Both libdirs: an x64 install puts libsgx_urts* under lib64, an x86 one under lib.
export LD_LIBRARY_PATH="$SGX_SDK/lib64:$SGX_SDK/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

ran=0
names=()
results=()

for mk in "$here"/*/Makefile; do
    [ -e "$mk" ] || continue
    dir="$(dirname "$mk")"
    name="$(basename "$dir")"
    ran=$((ran + 1))

    group_start "$name (build + run, SGX_MODE=$SGX_MODE)"
    status="PASS"
    if ! make -C "$dir" SGX_MODE="$SGX_MODE"; then
        echo "[$name] BUILD FAILED"
        status="BUILD-FAIL"
    elif timeout "$RUN_TIMEOUT" make -C "$dir" SGX_MODE="$SGX_MODE" run; then
        echo "[$name] PASS"
    else
        rc=$?
        if [ "$rc" -eq 124 ]; then
            echo "[$name] TIMEOUT after ${RUN_TIMEOUT}s"
            status="TIMEOUT"
        else
            echo "[$name] FAIL (exit $rc)"
            status="FAIL"
        fi
    fi
    make -C "$dir" clean >/dev/null 2>&1 || true
    group_end

    names+=("$name")
    results+=("$status")
done

if [ "$ran" -eq 0 ]; then
    echo "ERROR: no tests found under $here" >&2
    exit 1
fi

# ---- summary ---------------------------------------------------------------
pass_n=0
fail_n=0
for r in "${results[@]}"; do
    if [ "$r" = "PASS" ]; then
        pass_n=$((pass_n + 1))
    else
        fail_n=$((fail_n + 1))
    fi
done

printf '\n===== Functional test summary (SGX_MODE=%s) =====\n' "$SGX_MODE"
for i in "${!names[@]}"; do
    printf '  %-28s %s\n' "${names[$i]}" "${results[$i]}"
done
printf '  %-28s %d passed, %d failed, %d total\n' "----" "$pass_n" "$fail_n" "$ran"

# Markdown table for the GitHub Actions job summary, when available.
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
        printf '## Functional tests (SGX_MODE=%s)\n\n' "$SGX_MODE"
        printf '| Test | Result |\n| --- | :---: |\n'
        for i in "${!names[@]}"; do
            case "${results[$i]}" in
                PASS)       icon="\xE2\x9C\x85 PASS" ;;
                TIMEOUT)    icon="\xE2\x8F\xB1 TIMEOUT" ;;
                BUILD-FAIL) icon="\xF0\x9F\xA7\xB1 BUILD-FAIL" ;;
                *)          icon="\xE2\x9D\x8C FAIL" ;;
            esac
            printf '| %s | %b |\n' "${names[$i]}" "$icon"
        done
        printf '\n**%d passed, %d failed, %d total**\n' "$pass_n" "$fail_n" "$ran"
    } >> "$GITHUB_STEP_SUMMARY"
fi

if [ "$fail_n" -ne 0 ]; then
    echo "SDK functional tests: FAIL ($fail_n of $ran failed)"
    exit 1
fi
echo "SDK functional tests: PASS ($ran test(s))"
