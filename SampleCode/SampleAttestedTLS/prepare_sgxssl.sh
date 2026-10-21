#!/usr/bin/env bash
#
# Copyright (C) 2011-2021 Intel Corporation. All rights reserved.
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

set -euo pipefail

project_dir="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
echo "project_dir is $project_dir"
sgxssl_dir=${SGXSSL_DIR:-$project_dir/sgxssl}
sgx_debug=${SGX_DEBUG:-1}
mode=${1:-build}
openssl_out_dir=$sgxssl_dir/openssl_source
openssl_ver_name=openssl-3.5.9
intel_sgx_ssl_url=https://github.com/intel/intel-sgx-ssl
sgxssl_release_tag=3.5.9
build_script=$sgxssl_dir/Linux/build_openssl.sh
dependency_revision_file=$sgxssl_dir/.sample_dependency_revision
dependency_revision=$sgxssl_release_tag:$openssl_ver_name
server_url_path=https://www.openssl.org/source
full_openssl_url=$server_url_path/$openssl_ver_name.tar.gz

DependencyRevisionMatches() {
	[ -f "$build_script" ] &&
	[ -f "$dependency_revision_file" ] &&
	[ "$(<"$dependency_revision_file")" = "$dependency_revision" ] &&
	[ "$(git -C "$sgxssl_dir" describe --tags --exact-match HEAD 2>/dev/null)" = "$sgxssl_release_tag" ]
}

FileExists() {
	pushd "$sgxssl_dir/Linux/"
	if [ "$sgx_debug" = 0 ] ; then
		echo "build release mode openssl"
		make clean sgxssl_no_mitigation
	else
		echo "build debug mode openssl"
		make clean sgxssl_no_mitigation DEBUG=1
	fi
	echo "build sgxssl completed"
	popd
}

# The released Intel(R) SGX SSL build_openssl.sh builds the crypto library only
# (libsgx_tsgxssl_crypto[d].a). This sample terminates the TLS session INSIDE the
# enclave, so it also needs the trusted libssl (the SSL_* protocol API). OpenSSL's
# Configure already produced a Makefile that can build libssl.a from the very same
# tree, with the identical SGX build flags (sgx_config.conf + mitigations) that
# build_openssl.sh baked in via `perl Configure` -- so `make libssl.a` compiles
# ssl/*.o with the same flags as libcrypto.a. We then apply the exact same
# post-processing build_openssl.sh applies to libcrypto: an objcopy that renames the
# .init section (an SGX requirement -- enclaves can't carry a standard .init section).
BuildSslLib() {
	local ossl_build_dir=$openssl_out_dir/$openssl_ver_name
	local pkg_lib=$sgxssl_dir/Linux/package/lib64
	local ssl_out=libsgx_tsgxssl_ssl.a
	if [ -f "$pkg_lib/libsgx_tsgxssl_cryptod.a" ]; then
		ssl_out=libsgx_tsgxssl_ssld.a
	fi
	if [ -f "$pkg_lib/$ssl_out" ]; then
		echo "trusted libssl ($ssl_out) already present, skipping"
		return 0
	fi
	# Reuse upstream's own .init rename argument so the value is provably theirs.
	local init_rename
	local -a init_rename_args
	if ! init_rename=$(grep -m 1 -o -- '--rename-section[[:space:]]*\.init=[^[:space:]]*' "$build_script"); then
		echo "ERROR: could not find the .init rename step in $build_script;" \
		     "upstream build_openssl.sh format changed, please re-check." >&2
		exit 1
	fi
	echo "building trusted libssl ($ssl_out) for in-enclave TLS"
	# Same sequence build_openssl.sh runs for libcrypto, applied to libssl:
	#   make libssl.a -> cp into package/lib64 -> objcopy .init rename
	make -C "$ossl_build_dir" libssl.a
	cp "$ossl_build_dir/libssl.a" "$pkg_lib/$ssl_out"
	read -ra init_rename_args <<< "$init_rename"
	objcopy "${init_rename_args[@]}" "$pkg_lib/$ssl_out"
	echo "trusted libssl built -> $pkg_lib/$ssl_out"
}

debug=false

if [ "$debug" = true ] ; then
	read -n 1 -p "download souce code only, because we need to build ourselves"
fi

openssl_chksum=603f5602e2eef00d77fbd429d34dcd5822bb301757a1bc9cdb24c670f1eb859a
if [ "$mode" = "check" ]; then
	if DependencyRevisionMatches; then
		exit 0
	fi
	exit 1
fi

if [ -d "$sgxssl_dir" ] && ! DependencyRevisionMatches; then
	echo "ERROR: existing SGX SSL workspace at $sgxssl_dir does not match" >&2
	echo "       the required dependency revision $dependency_revision." >&2
	echo "       Preserve any local changes, then move or remove the directory" >&2
	echo "       manually and rerun this script." >&2
	exit 1
fi

if [ ! -f "$build_script" ]; then
	git clone --branch "$sgxssl_release_tag" "$intel_sgx_ssl_url" "$sgxssl_dir"
	printf '%s\n' "$dependency_revision" > "$dependency_revision_file"
fi

rm -f "$sgxssl_dir/check_sum_openssl.txt"
if [ ! -f "$openssl_out_dir/$openssl_ver_name.tar.gz" ]; then
	wget "$full_openssl_url" -P "$openssl_out_dir"
	echo "downloading OpenSSL source code now..."
fi
sha256sum "$openssl_out_dir/$openssl_ver_name.tar.gz" > "$sgxssl_dir/check_sum_openssl.txt"
if ! grep -qF "$openssl_chksum" "$sgxssl_dir/check_sum_openssl.txt"; then
	echo "File $openssl_out_dir/$openssl_ver_name.tar.gz checksum failure"
	rm -f "$openssl_out_dir/$openssl_ver_name.tar.gz"
	exit 1
fi


if [ "$mode" = "nobuild" ]; then
	exit 0
fi

if [ "$debug" = false ] ; then
	echo "only when debug is turned off, can script go here"
	FileExists
	BuildSslLib
	echo "endof of build sgxssl"
	exit 0
fi

echo "end of script"
