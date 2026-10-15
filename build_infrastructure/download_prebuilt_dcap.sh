#!/usr/bin/env bash
#
# Copyright(c) 2011-2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#
# Fetch, verify and unpack the DCAP release's OpenSSL prebuilt into prebuilt/dcap/openssl.
# OFFLINE_BUILD=1: no download; use the archive pair placed in the repository root, else keep an
#   intact earlier unpack of it (README.md, "Offline builds").

top_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out_dir=$top_dir
dcap_version=1.27
prebuilt_file_name=prebuilt_dcap_${dcap_version}.tar.gz
checksum_file=SHA256SUM_prebuilt_dcap_${dcap_version}.cfg
server_url_path=https://download.01.org/intel-sgx/sgx-dcap/${dcap_version}/linux/
server_ae_url=$server_url_path/$prebuilt_file_name
server_checksum_url=$server_url_path/$checksum_file
openssl_dir=prebuilt/dcap/openssl
# sha256 of every file unpacked from this archive; named per archive, so another release's
# unpack, or a file changed since, is not reused. Outside $openssl_dir, which a BOM ships whole.
manifest=prebuilt/dcap/.openssl-$prebuilt_file_name.sha256
# What the SDK build needs at minimum; checked after unpacking.
openssl_required=(
    "$openssl_dir/inc/openssl/opensslv.h"
    "$openssl_dir/inc/openssl/evp.h"
    "$openssl_dir/lib/linux64/libcrypto.a"
)

unpack_intact() { [ -f "$manifest" ] && sha256sum -c --quiet --strict "$manifest" >/dev/null 2>&1; }

cd "$out_dir" || exit 1

if [ "${OFFLINE_BUILD:-0}" = "1" ]; then
    if [ ! -f "$prebuilt_file_name" ] || [ ! -f "$checksum_file" ]; then
        if unpack_intact; then
            echo "OFFLINE_BUILD=1: no $prebuilt_file_name to unpack; keeping the intact earlier unpack in $openssl_dir."
            exit 0
        fi
        echo "ERROR: OFFLINE_BUILD=1, so the OpenSSL prebuilt (needed to build the SDK) cannot be"
        echo "       downloaded, and $openssl_dir holds no intact unpack of $prebuilt_file_name ($manifest)."
        echo "       Place $prebuilt_file_name and $checksum_file"
        echo "       (from $server_url_path) in $out_dir and re-run."
        exit 1
    fi
    echo "OFFLINE_BUILD=1: using the provided $prebuilt_file_name and $checksum_file."
    downloaded=0
else
    rm -f "$prebuilt_file_name" "$checksum_file"
    if ! wget "$server_ae_url" -P "$out_dir"; then
        echo "Fail to download file $server_ae_url"
        exit 1
    fi
    if ! wget "$server_checksum_url" -P "$out_dir"; then
        echo "Fail to download file $server_checksum_url"
        exit 1
    fi
    downloaded=1
fi

if ! sha256sum -c "$checksum_file"; then
    echo "Checksum verification failure"
    exit 1
fi

rm -rf prebuilt
tar --no-same-owner --no-same-permissions -zxf "$prebuilt_file_name" prebuilt/openssl || { echo "Fail to extract $prebuilt_file_name"; exit 1; }
if ! { mkdir -p prebuilt/dcap && mv prebuilt/openssl "$openssl_dir"; }; then
    echo "Fail to move OpenSSL prebuilts into $openssl_dir"
    exit 1
fi
missing=""
for f in "${openssl_required[@]}"; do
    [ -f "$f" ] || missing="$missing         $f"$'\n'
done
if [ -n "$missing" ]; then
    echo "ERROR: $prebuilt_file_name did not provide all the OpenSSL files the SDK build needs; missing:"
    printf '%s' "$missing"
    exit 1
fi
find "$openssl_dir" -type f -print0 | sort -z | xargs -0 sha256sum > "$manifest" || exit 1
if [ "$downloaded" = "1" ]; then
    rm -f "$prebuilt_file_name" "$checksum_file"
fi
