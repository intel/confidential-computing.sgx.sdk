#
# Copyright (C) 2011-2019 Intel Corporation. All rights reserved.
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

%define _unpackaged_files_terminate_build 0
%define _install_path @install_path@
%define _helper_command @helper_command@
%define _license_file COPYING

Name:           sgxsdk
Version:        @version@
Release:        1%{?dist}
Summary:        Intel(R) SGX SDK
Group:          Development/Libraries

License:        BSD License
URL:            https://github.com/intel/linux-sgx
Source0:        %{name}-%{version}.tar.gz

%description
Intel(R) SGX SDK

%prep
%setup -qc

%install
make DESTDIR=%{?buildroot} install
install -d %{?buildroot}%{_docdir}/%{name}
find %{?_sourcedir}/package/licenses/ -type f -print0 | xargs -0 -n1 cat >> %{?buildroot}%{_docdir}/%{name}/%{_license_file}
echo "%{_install_path}" > %{_specdir}/listfiles
find %{?buildroot} | sort | \
awk '$0 !~ last "/" {print last} {last=$0} END {print last}' | \
sed -e "s#^%{?buildroot}##" | \
grep -v "^%{_install_path}" >> %{_specdir}/listfiles || :
%{_helper_command}

%files -f %{_specdir}/listfiles

%changelog


* @date@ Intel Confidential Computing Team <confidential.computing@intel.com> - @version@-1
- Release v2.31
  See https://github.com/intel/confidential-computing.sgx.sdk/releases/tag/sgx_2.31 for full release notes.

- Key changes:
  1. [BREAKING] Removed the OpenSSL/SGXSSL crypto build option (`USE_OPT_LIBS=0`),
     deprecated in 2.30. Intel(R) IPP crypto - open source as the Intel(R)
     Cryptography Primitives Library - is now the only `sgx_tcrypto` backend.
     - No impact on the default build, nor on the `sgx_tcrypto` API/ABI or the
       `sgx_tcrypto.h` header: they are unchanged, so enclave sources need no edits.
     - Affects only builds that explicitly passed `USE_OPT_LIBS=0`; the flag now
       aborts the build with a migration hint. `USE_OPT_LIBS=1` is still accepted.
     - For OpenSSL's wider libcrypto inside an enclave, link the standalone
       Intel(R) SGX SSL library (https://github.com/intel/intel-sgx-ssl) directly.
       This is independent of how the SDK was built, coexists with the IPP-based
       SDK, and is demonstrated by the SampleAttestedTLS sample.
  2. Extended `sgx_ql_qv_supplemental_t` with Migration TD fields and
     `tee_report_type` in supplemental data minor version 6.
  3. Added security hardening and bug fixes across uRTS, Protected FS,
     the SGX debugger and trusted runtime libraries.
  4. Fixed a switchless start-up race in which an untrusted worker could crash
     the host process. The fix is in the static `libsgx_uswitchless.a`;
     applications using switchless calls must be relinked to pick it up.

* Fri Jul 31 2026 Intel Confidential Computing Team <confidential.computing@intel.com> - 2.30.100.1-1
- Release v2.30
  See https://github.com/intel/confidential-computing.sgx/releases/tag/sgx_2.30 for full release notes.

* Thu Apr 30 2026 Intel Confidential Computing Team <confidential.computing@intel.com> - 2.29.100.1-1
- Release v2.29
  See https://github.com/intel/confidential-computing.sgx/releases/tag/sgx_2.29 for full release notes.

- Key changes:
  1. ADDED `sgx_dcap_constant_val.h` header (from TVL) that includes common QvE and QAE identity verification constants.
  2. ADDED `sgx_dcap_qal_types.h` header containing common QAL types.
     Origin: extracted from `sgx_dcap_qal.h` (part of libsgx-dcap-quote-verify-devel package)

* Tue Mar 03 2026 Intel Confidential Computing Team <confidential.computing@intel.com> - 2-28.100.1-1
- Release v2.28
  See https://github.com/intel/confidential-computing.sgx/releases/tag/sgx_2.28 for full release notes.

- Key changes:
  1. [BREAKING] Removed deprecated functionality based on EPID (Enhanced Privacy ID):
     - Following headers and supporting libraries have been removed: 
         sgx_uae_epid.h (+ libsgx_epid.so/libsgx_epid_sim.so)
         sgx_key_exchange.h, sgx_ukey_exchange.h, sgx_tkey_exchange.edl, sgx_tkey_exchange.h (+sgx_ukey_exchange.a, sgx_tkey_exchange.a),
     - Deprecated `sgx_quote_t` (v1, EPID-based) and related structures. ECDSA-based Quote version 3+ continue to be supported.

  2. [BREAKING] Removed code supporting the deprecated Launch Enclave, whitelist management and the supporting "out-of-tree" Linux SGX driver.
     Recommended launch mechanism continues to be the Flexible Launch Control via the in-kernel SGX driver.
     - The supporting library stub libsgx_launch.so and libsgx_launch_sim.so have been removed
     - The sgx_uae_launch.h has been deprecated and all the LE-specific launch definitions:
         get_launch_token()
         sgx_get_whitelist()
         sgx_get_whitelist_size()
         sgx_register_wl_cert_chain()
       now return SGX_ERROR_FEATURE_NOT_SUPPORTED.

  3. EPID-specific RemoteAttestation sample has been removed. Refer to `SampleAttestedTLS` or samples in the DCAP repository
     (i.e. https://github.com/intel/confidential-computing.tee.dcap/tree/main/SampleCode/QuoteVerificationSample)
     for ECDSA attestation examples.     


* Thu Dec 18 2025 Intel Confidential Computing Team <confidential.computing@intel.com> - 2.27.100.1-1
- Release v2.27
  See release notes at https://github.com/intel/confidential-computing.sgx/releases/tag/sgx_2.27 for more details and historical changelog
