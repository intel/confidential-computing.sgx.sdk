Building the Intel&reg; SGX SDK for Linux\* OS
==============================================

This document describes how to build the Intel&reg; SGX SDK and the enclave runtime packages from source. See [README.md](README.md) for an overview of the repository, and [INSTALL.md](INSTALL.md) for how to install and test the build output.

- [Prerequisites](#prerequisites)
- [Build the Intel® SGX SDK](#build-the-intel-sgx-sdk)
- [Build the Intel® SGX Enclave Runtime Packages](#build-the-intel-sgx-enclave-runtime-packages)
- [Offline builds](#offline-builds)
- [Compiler warnings as errors](#compiler-warnings-as-errors)

## Prerequisites
- Ensure that you have one of the [supported operating systems](README.md#supported-operating-systems).

- Use the following command(s) to install the required tools to build the Intel&reg; SGX SDK:
  * On Debian 12 and Debian 13:
    ```bash
    sudo apt-get install build-essential ocaml ocamlbuild automake autoconf \
        libtool wget python3 libssl-dev git cmake perl
    sudo update-alternatives --install /usr/bin/python python /usr/bin/python3 1
    ```
  * On Ubuntu 22.04, Ubuntu 24.04, and Ubuntu 26.04:
    ```bash
    sudo apt-get install build-essential ocaml ocamlbuild automake autoconf \
        libtool wget python-is-python3 libssl-dev git cmake perl
    ```
  * On Red Hat Enterprise Linux 9 and 10:
    ```bash
    sudo yum groupinstall 'Development Tools'
    sudo yum install ocaml ocaml-ocamlbuild wget python3 openssl-devel git cmake perl
    ```
  * On CentOS Stream 9 and 10, and Azure Linux 3.0:
    ```bash
    sudo dnf group install 'Development Tools'
    sudo dnf install ocaml ocaml-ocamlbuild redhat-rpm-config openssl-devel \
        wget rpm-build git cmake perl python3
    ```
  * On Anolis OS 8.10:
    ```bash
    sudo dnf group install 'Development Tools'
    sudo dnf --enablerepo=powertools install ocaml ocaml-ocamlbuild \
        redhat-rpm-config openssl-devel wget rpm-build git cmake perl python3
    sudo alternatives --set python /usr/bin/python3
    ```
  * On SUSE Linux Enterprise Server 15 SP7 and 16:
    ```bash
    sudo zypper install --type pattern devel_basis
    sudo zypper install ocaml ocaml-ocamlbuild automake autoconf libtool wget \
        python3 libopenssl-devel rpm-build git cmake perl
    sudo update-alternatives --install /usr/bin/python python /usr/bin/python3 1
    ```
  > ℹ️ **Note:** To build the Intel&reg; SGX SDK, gcc 7.3+ and glibc 2.27+ are required.
  > <br>
  >
  > <details>
  >
  > <summary><b>GNU <code>binutils</code> requirement</b></summary>
  >
  > Starting with version [**2.31**](https://github.com/intel/confidential-computing.sgx/releases/tag/sgx_2.31), the build no longer downloads the patched prebuilt GNU `binutils` toolset (`as`, `ld`, `objdump`, `ar`, `ranlib`, and `objcopy`).
  > The toolchains supplied by all [supported operating systems](README.md#supported-operating-systems) have been validated with the GNU assembler options (`-mlfence-after-load`, `-mlfence-before-indirect-branch`, and `-mlfence-before-ret`) required by the `CVE-2020-0551` mitigation builds.
  > Before building the mitigation variants, `make` probes the compiler-selected assembler and reports an early configuration error if these options are unavailable.
  >
  > Debian 10 was the last supported platform that required the prebuilt toolset.
  > The [last published package of patched GNU `binutils`](https://download.01.org/intel-sgx/sgx-linux/2.30.1/as.ld.objdump.r4.tar.gz) remains available for legacy operating systems.
  > </details>

- Clone this repository and prepare the submodules and prebuilt binaries:
  ```bash
  git clone --recurse-submodules \
      https://github.com/intel/confidential-computing.sgx.sdk.git sgx-sdk
  cd sgx-sdk && make preparation
  ```
  `make preparation` initialises git submodules, applies patches, and fetches prebuilt binaries: the IPP Crypto libraries (`build_infrastructure/download_prebuilt.sh`; skipped with `USE_PREBUILT_IPP=no`, after which `make ipp` builds them from source) and the OpenSSL prebuilt from the DCAP release (`build_infrastructure/download_prebuilt_dcap.sh`).
  To prepare without network access, see [Offline builds](#offline-builds).
  If you prefer to initialise submodules manually, do so before running `make preparation`:
  ```bash
  git submodule update --init --recursive
  ```

  > 💡 **Tip:** `download_prebuilt.sh` uses `wget` to fetch over the network. If you are behind a proxy, set the relevant proxy variables first, e.g.:
  > ```bash
  > export https_proxy=http://proxy:port
  > export no_proxy=localhost,127.0.0.1
  > ```

  > ℹ️ **Note:** When pulling a new release, run `make distclean` first if patched submodules changed — this avoids patch conflicts (`error: Your local changes to the following files would be overwritten by checkout`).
  > **Caution:** this deletes all submodule working trees; commit any local changes first.
  > ```bash
  > make distclean
  > ```

## Build the Intel&reg; SGX SDK
> [!NOTE]
> After pulling a new release, run `make distclean` and `make preparation` again to update changed submodules.

- To build the Intel&reg; SGX SDK with the default configuration:
  ```bash
  make sdk
  ```
  `make sdk` runs three sequential sub-make passes with `MITIGATION-CVE-2020-0551` set to `LOAD`, `CF`, and unset, producing a full set of mitigation variants in `build/`.

  Key build variables (passed as `make <target> VAR=value`):

  | Variable | Default | Effect |
  |---|---|---|
  | ~~`USE_OPT_LIBS`~~ | — | Crypto library choice. OBSOLETE - **Removed in 2.31** — see the note below |
  | `DEBUG` | `0` | Set to `1` to include debug symbols |

  <br>

  <!-- DOC_MAINTENANCE: Remove the USE_OPT_LIBS note, and its struck-through row in the table above, in the future, after a few release cycles (i.e., v2.34++) -->
  > ℹ️ **Note:**
  > Selection of SDK library flavors (`USE_OPT_LIBS`) has been **removed** in [**2.31**](https://github.com/intel/confidential-computing.sgx/releases/tag/sgx_2.31).
  > Passing a value other than `1` (default crypto backend, [Intel&reg; Cryptography Primitives Library](https://github.com/intel/cryptography-primitives)-based), aborts the build with a migration hint.
  >
  > Legacy options:
  > - `USE_OPT_LIBS=2` / `=3` (the prebuilt "optimized" Intel string/math libraries) were dropped after [**2.29**](https://github.com/intel/confidential-computing.sgx/releases/tag/sgx_2.29).
  > - `USE_OPT_LIBS=0` (the OpenSSL/SGXSSL `sgx_tcrypto` backend) was dropped in [**2.31**](https://github.com/intel/confidential-computing.sgx/releases/tag/sgx_2.31).
  > <br>
  >
  > <details>
  >
  > <summary><b>Migrating off <code>USE_OPT_LIBS=0</code> (SGXSSL-based)</b></summary>
  >
  > - If `USE_OPT_LIBS=0` was used only to select the SGXSSL implementation of `sgx_tcrypto`, simply drop the flag and run `make sdk`.
  >   The `sgx_tcrypto` API and `sgx_tcrypto.h` are unchanged, so no enclave source changes are required; only the backing implementation differs.
  > - If OpenSSL's wider `libcrypto` is needed inside the enclave, build the standalone [intel/intel-sgx-ssl](https://github.com/intel/intel-sgx-ssl) project and link `libsgx_tsgxssl` + `libsgx_tsgxssl_crypto` into the enclave.
  >   This is independent of how the SDK was built and coexists with the IPP-based SDK — see [`SampleCode/SampleAttestedTLS`](SampleCode/SampleAttestedTLS).
  > </details>

- To build without CVE-2020-0551 mitigations (single pass):
  ```bash
  make sdk_no_mitigation
  ```

- To build the Intel&reg; SGX SDK with debug information:
  ```bash
  make sdk DEBUG=1
  ```

- By default the build prints one short line per build step, naming the source it compiles or the file it produces (`CXX  <=  sdk/tlibc/foo.cpp`, `LINK =>  build/linux/sgx_sign`), plus warnings and errors. To see the full command line of every step instead (useful when diagnosing a build failure, e.g. with a newer toolchain), add `V=1` to a build target such as `make sdk`, `make sdk_install_pkg` or `make enclave_runtime`. It also makes the CMake-built and automake-built dependencies print their commands, and prints the full compiler output of tlibc, compiler-rt and tlibcxx, which by default goes to a `*.stderr.log` file in the build directory. CMake's `VERBOSE=1` is accepted as an alias. Neither changes what is built, only what is printed. The installation steps of the makefile shipped inside the SDK installer (also run by `make rpm_sdk_pkg`) are not covered:
  ```bash
  make sdk V=1
  ```

- To clean the files generated by a previous `make sdk`:
  ```bash
  make clean
  ```
- To build and package the SDK installer:
  ```bash
  make sdk_install_pkg
  ```
  `sdk_install_pkg` depends on `sdk`, so it runs all three mitigation-mode passes automatically before packaging. The result is a **single** `.bin` installer (`sgx_linux_x64_sdk_${version}.bin` under `build_infrastructure/linux/installer/bin/`) that bundles all three mitigation variants (LOAD, CF, none). There is no need to run `make sdk` separately first.

  To include debug symbols in the installer:
  ```bash
  make sdk_install_pkg DEBUG=1
  ```
  For a no-mitigation-only installer:
  ```bash
  make sdk_install_pkg_no_mitigation
  ```

## Build the Intel&reg; SGX Enclave Runtime Packages

The SGX enclave runtime (`libsgx-urts`, `libsgx-enclave-common`) lives in `enclave_runtime/` and is packaged here independently of the SDK installer. The consolidated repo ([confidential-computing.sgx](https://github.com/intel/confidential-computing.sgx)) pulls these in automatically as part of `make deb_local_repo` / `make rpm_local_repo`.

- To build and package the enclave runtime (DEB — `libsgx-urts`, `libsgx-enclave-common`, `libsgx-headers`):
  ```bash
  make deb_sgx_sdk_pkg
  ```
  Or individually:
  ```bash
  make deb_libsgx_urts
  make deb_libsgx_enclave_common
  ```
- To build and package the enclave runtime (RPM):
  ```bash
  make rpm_sgx_sdk_pkg
  ```
  Or individually:
  ```bash
  make rpm_libsgx_urts
  make rpm_libsgx_enclave_common
  ```
- To build the runtime libraries only (without packaging):
  ```bash
  make enclave_runtime
  ```

## Offline builds
Pass `OFFLINE_BUILD=1` to run `make preparation`, and every build target after it, without network access, e.g. in a distribution's package build.
Nothing is then fetched or downloaded: each step works from what is already in the tree, and one that would need the network stops with an error naming what is missing.
Pass the flag to every `make` command (or `export OFFLINE_BUILD=1`), so that a missing source fails the build rather than being fetched.

```bash
git submodule update --init --recursive   # while still online, or provide the sources as below
make preparation OFFLINE_BUILD=1
make ipp OFFLINE_BUILD=1                  # only when IPP Crypto is built from source
make sdk_install_pkg OFFLINE_BUILD=1
```

What has to be in place beforehand:

- **Submodule sources** — checked out by `git submodule update --init --recursive`, or extracted from source archives into the submodule paths at the pinned commits (`git submodule status`); a tree without git metadata works too.
  Patching them still needs the `git` command, but no network.
  Required: `external/openmp/openmp_code`, `external/protobuf/{protobuf_code,abseil-cpp}`, `external/sgx-emm/emm_src`, `external/cbor/libcbor` and `external/libcxxrt/libcxxrt_code`;
  `external/ippcp_internal/ipp-crypto` only when building IPP Crypto from source, and `external/gtest/src` only for `make test`.
- **IPP Crypto** — a prebuilt archive is used if present: `optimized_libs_<version>.tar.gz` and its `SHA256SUM_prebuilt_<version>.cfg`, as published at the URL in `build_infrastructure/download_prebuilt.sh`, placed in the repository root.

  | `USE_PREBUILT_IPP` | With `OFFLINE_BUILD=1` |
  |---|---|
  | unset | Prebuilt if available (the archive above, or an intact earlier unpack of it), otherwise built from source |
  | `yes` | Prebuilt required; preparation fails if it is not available |
  | `no`  | Built from source by `make ipp` (or a `*_from_source` target) |
- **OpenSSL prebuilt** — required, as the SDK builds against its headers and static `libcrypto`. Place `prebuilt_dcap_<version>.tar.gz` and `SHA256SUM_prebuilt_dcap_<version>.cfg` (see `build_infrastructure/download_prebuilt_dcap.sh`) in the repository root, or keep an intact earlier unpack of it; with neither, preparation fails.

Archives placed in the repository root are checksum-verified, unpacked, and left in place.
Each unpack records the sha256 of every file it unpacked (a `.sha256` manifest named after the archive), and only an intact one is reused: an unpack from another release, a changed file, or a tree from before this record existed needs the archive placed once more, or one online `make preparation`.
`make distclean OFFLINE_BUILD=1` keeps the submodule sources and the unpacked prebuilts, as they could not be fetched again.

## Compiler warnings as errors
By default the build passes `-Werror`, so any compiler warning fails it.
A newer compiler than the ones validated here may emit warnings the code has not been adjusted for yet; to build anyway (e.g. in a distribution's package build), pass `WERROR=0`:

```bash
make sdk_install_pkg WERROR=0
make enclave_runtime WERROR=0
```

`WERROR=0` drops only the blanket `-Werror`; the warnings are still reported, and targeted checks such as `-Werror=format-security` stay in force.
Like `OFFLINE_BUILD`, it is exported to sub-makes, so pass it to every `make` command (or `export WERROR=0`).
`WERROR=1` (the default) keeps the strict behavior.
