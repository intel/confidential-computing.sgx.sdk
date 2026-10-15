#!/usr/bin/env bash
#
# Copyright(c) 2011-2026 Intel Corporation
# SPDX-License-Identifier: BSD-3-Clause
#
# Fetch, verify and unpack the prebuilt IPP Crypto libraries into external/ippcp_internal.
# OFFLINE_BUILD=1: no download; use the archive pair placed in the repository root, else keep an
#   intact earlier unpack of it (README.md, "Offline builds").
# --check: exit 0 if a usable prebuilt is available without downloading; read-only.
# no_prebuilt_ipp: legacy no-op (the archive holds only IPP Crypto).

top_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out_dir=$top_dir
VERSION=2.31
optlib_name=optimized_libs_${VERSION}.tar.gz
checksum_file=SHA256SUM_prebuilt_${VERSION}.cfg
server_url_path=https://download.01.org/intel-sgx/sgx-linux/${VERSION}
server_optlib_url=$server_url_path/$optlib_name
server_checksum_url=$server_url_path/$checksum_file
ipp_dir=external/ippcp_internal
ipp_lib_dir=$ipp_dir/lib/linux/intel64
# sha256 of every file unpacked from this archive; named per archive, so another release's
# unpack, or a file changed since (e.g. by 'make ipp'), is not reused.
manifest=$ipp_dir/.prebuilt-$optlib_name.sha256
# What the SDK build consumes: a library per mitigation flavor, plus headers.
ipp_required=(
    "$ipp_lib_dir/no_mitigation/libippcp.a"
    "$ipp_lib_dir/cve_2020_0551_load/libippcp.a"
    "$ipp_lib_dir/cve_2020_0551_cf/libippcp.a"
    "$ipp_dir/inc/ippcp.h"
    "$ipp_dir/inc/ippcpdefs.h"
    "$ipp_dir/inc/ippcpversion.h"
    "$ipp_dir/inc/fips_cert.h"
)

# Verifies the archive pair: this archive's checksum entry (the file lists other prebuilts too;
# unlisted fails), then its members, not the tree -- stale files there could mask missing ones.
verify_archive() {
    local members f missing=""
    if ! awk -v f="$optlib_name" '$2 == f || $2 == "*" f' "$checksum_file" | sha256sum -c -; then
        echo "Checksum verification failure"
        return 1
    fi
    if ! members="$(tar -tzf "$optlib_name")"; then
        echo "Fail to read $optlib_name"
        return 1
    fi
    for f in "${ipp_required[@]}"; do
        grep -qxF -- "$f" <<<"$members" || missing="$missing         $f"$'\n'
    done
    if [ -n "$missing" ]; then
        echo "ERROR: $optlib_name does not provide all the IPP Crypto files the SDK build needs; missing:"
        printf '%s' "$missing"
        return 1
    fi
}

unpack_intact() { [ -f "$manifest" ] && sha256sum -c --quiet --strict "$manifest" >/dev/null 2>&1; }

if [ "$1" = "no_prebuilt_ipp" ]; then
    echo "Prebuilt IPP Crypto libraries not requested; nothing to download."
    exit 0
fi

cd "$out_dir" || exit 1

if [ "$1" = "--check" ]; then
    if [ -f "$optlib_name" ] && [ -f "$checksum_file" ]; then
        out="$(verify_archive 2>&1)" && exit 0
        { echo "NOTE: $optlib_name is not usable:"; echo "$out"; } >&2
        exit 1
    fi
    unpack_intact
    exit
fi

if [ "${OFFLINE_BUILD:-0}" = "1" ]; then
    if [ ! -f "$optlib_name" ] || [ ! -f "$checksum_file" ]; then
        if unpack_intact; then
            echo "OFFLINE_BUILD=1: no $optlib_name to unpack; keeping the intact earlier unpack in $ipp_dir."
            exit 0
        fi
        echo "ERROR: OFFLINE_BUILD=1, so the prebuilt IPP Crypto libraries cannot be downloaded, and"
        echo "       $ipp_dir holds no intact unpack of $optlib_name ($manifest)."
        echo "       Either place $optlib_name and $checksum_file (from $server_url_path/)"
        echo "       in $out_dir, or build IPP Crypto from source instead:"
        echo "       'make preparation OFFLINE_BUILD=1 USE_PREBUILT_IPP=no', then 'make ipp OFFLINE_BUILD=1'."
        exit 1
    fi
    echo "OFFLINE_BUILD=1: using the provided $optlib_name and $checksum_file."
    downloaded=0
else
    rm -f "$optlib_name" "$checksum_file"
    if ! wget "$server_optlib_url" -P "$out_dir"; then
        echo "Fail to download file $server_optlib_url"
        exit 1
    fi
    if ! wget "$server_checksum_url" -P "$out_dir"; then
        echo "Fail to download file $server_checksum_url"
        exit 1
    fi
    downloaded=1
fi

verify_archive || exit 1
rm -f "$ipp_dir"/.prebuilt-*.sha256
if ! tar --no-same-owner --no-same-permissions -zxf "$optlib_name"; then
    echo "Fail to extract $optlib_name"
    exit 1
fi
tar -tzf "$optlib_name" | grep -v '/$' | tr '\n' '\0' | xargs -0 sha256sum > "$manifest" || exit 1
if [ "$downloaded" = "1" ]; then
    rm -f "$optlib_name" "$checksum_file"
fi
