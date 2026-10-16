Intel&reg; Software Guard Extensions SDK for Linux\* OS
=====================================================

- [Intel® Software Guard Extensions SDK for Linux\* OS](#intel-software-guard-extensions-sdk-for-linux-os)
  - [Introduction](#introduction)
  - [Repository layout](#repository-layout)
  - [License](#license)
  - [Contributing](#contributing)
  - [Documentation](#documentation)
  - [Downloads](#downloads)
  - [Quick Start](#quick-start)
    - [Containerized sample bring-up](#containerized-sample-bring-up)
  - [Supported Operating Systems](#supported-operating-systems)
  - [Building](#building) — [BUILDING.md](BUILDING.md)
    - [Prerequisites](BUILDING.md#prerequisites)
    - [Build the Intel® SGX SDK](BUILDING.md#build-the-intel-sgx-sdk)
    - [Build the Intel® SGX Enclave Runtime Packages](BUILDING.md#build-the-intel-sgx-enclave-runtime-packages)
    - [Offline builds](BUILDING.md#offline-builds)
  - [Installation](#installation) — [INSTALL.md](INSTALL.md)
    - [Install the Intel® SGX SDK](INSTALL.md#install-the-intel-sgx-sdk)
    - [Install the Intel® SGX Enclave Runtime Packages](INSTALL.md#install-the-intel-sgx-enclave-runtime-packages)
    - [Test the Intel® SGX SDK Package with the Code Samples](INSTALL.md#test-the-intel-sgx-sdk-package-with-the-code-samples)
    - [Compile and Run the Code Samples in the Hardware Mode](INSTALL.md#compile-and-run-the-code-samples-in-the-hardware-mode)
  - [Reproducibility](#reproducibility)


Introduction
------------
Intel&reg; Software Guard Extensions (Intel&reg; SGX) is an Intel technology for application developers seeking to protect select code and data from disclosure or modification.

This repository hosts the Intel&reg; SGX SDK and the Intel&reg; SGX enclave runtime for Linux\*. It provides the trusted and untrusted libraries, the build and signing tools (`sgx_edger8r`, `sgx_sign`, ...), the untrusted runtime system (`urts`) and the enclave-common loader API, and a set of [code samples](SampleCode). It is part of the [confidential-computing.sgx](https://github.com/intel/confidential-computing.sgx) project: it is consumed there as the `sdk` submodule, and it also builds on its own.

> [!NOTE]
> ### :jigsaw: This repository is the extracted Intel<sup>&reg;</sup> SGX SDK
> 
> Starting with [release 2.30](https://github.com/intel/confidential-computing.sgx/releases/tag/sgx_2.30), the _SDK_ (including _samples_) and the SGX _enclave runtime_ libraries were split out of the consolidated [:octocat: confidential-computing.sgx](https://github.com/intel/confidential-computing.sgx) project (previously under `sdk/` and `psw/`) and are vendored back there as the `sdk` submodule.[^sdk-split]
>  - The `sdk-extraction-2.30` *tag* captures the same source state ([ :label:  SGX](https://github.com/intel/confidential-computing.sgx/tree/sdk-extraction-2.30) ↔ [:label:  SGX SDK](https://github.com/intel/confidential-computing.sgx.sdk/tree/sdk-extraction-2.30)) at split.

[^sdk-split]: This is a source-layout change only: the consolidated build is unchanged and the released packages, installers and download locations are not affected.

The Intel&reg; SGX SDK for Windows\* is published separately, through [NuGet](https://www.nuget.org/packages/Intel.SGX.SDK) and the Intel Download Center; this repository tracks the Linux\* sources.

<a id="note-driver"></a>

> [!NOTE]
> The Linux\* kernel [includes the SGX driver](https://docs.kernel.org/arch/x86/sgx.html) since mainline release [`5.11`](https://git.kernel.org/torvalds/c/5583ff677b3108cde989b6d4fd1958e091420c0c) — no separate driver installation is needed on modern kernels. Device nodes are at `/dev/{sgx_enclave, sgx_provision}`. The platform must support and have [Flexible Launch Control](https://cc-enabling.trustedservices.intel.com/intel-sgx-sw-installation-guide-linux/02/installation_instructions/#driver-installation) configured.

**Related Projects**

The [confidential-computing.sgx](https://github.com/intel/confidential-computing.sgx) project assembles this SDK repository with the Intel&reg; SGX PSW, packaging, and reproducibility tooling. See its [Quick Start](https://github.com/intel/confidential-computing.sgx#quick-start) for end-to-end stack bring-up and its [installation guidance](https://github.com/intel/confidential-computing.sgx#installation) when you need the full software stack rather than just the SDK.

The [intel-sgx-ssl](https://github.com/intel/intel-sgx-ssl) project provides a full-strength general purpose cryptography library for Intel&reg; SGX enclave applications.
It is based on the underlying OpenSSL* Open Source project.
It is built and linked independently of this SDK — see [`SampleCode/SampleAttestedTLS`](SampleCode/SampleAttestedTLS) for a working example.

> Up to 2.30 the SDK could also be built in a SGXSSL-backed flavor (`USE_OPT_LIBS=0`), which re-backed `sgx_tcrypto` with OpenSSL.
> That [build combination was removed in 2.31](BUILDING.md#build-the-intel-sgx-sdk); linking this project directly, as above, is the supported way to use OpenSSL crypto in an enclave.

<a id="dcap-samples"></a>

The [Intel&reg; SGX Data Center Attestation Primitives (DCAP)](https://github.com/intel/confidential-computing.tee.dcap) project provides libraries and tools for ECDSA-based remote attestation. For concrete remote-attestation examples, start with the `QuoteGenerationSample` and `QuoteVerificationSample` in the DCAP repository's [`SampleCode/`](https://github.com/intel/confidential-computing.tee.dcap/tree/main/SampleCode).

Repository layout
-----------------
- [`sdk/`](sdk/) — the Intel&reg; SGX SDK: the trusted runtime and libraries (`trts`, `tlibc`, `tlibcxx`, `tlibcrypto`, `tservice`, `tprotected_fs`, ...), untrusted helper libraries, and the host tools (`sgx_edger8r`, `sgx_sign`, `sgx_encrypt`, ...).
- [`enclave_runtime/`](enclave_runtime/) — enclave runtime (launch) components of Intel&reg; SGX Platform Software (PSW): the untrusted runtime system (`urts`) and the enclave-common loader API (`enclave_common`).
- [`SampleCode/`](SampleCode/) — sample enclaves and host applications.
- [`common/`](common/) — shared headers and support code, including SGX API headers in `common/inc/`; the runtime-facing subset is provided by the `libsgx-headers` DEB/RPM package.
- [`external/`](external/) — third-party dependencies consumed as submodules (IPP crypto, protobuf/abseil, OpenMP, libcxxrt, cbor, SGX EMM, ...).
- [`build_infrastructure/`](build_infrastructure/) — packaging, installer and reproducibility scripts, including Docker container build helpers.


License
-------
See [License.txt](License.txt) for details.

Contributing
-------
See [CONTRIBUTING.md](CONTRIBUTING.md) for details.

For questions and general discussion, the [Intel&reg; SGX community forum](https://community.intel.com/t5/Intel-Software-Guard-Extensions/bd-p/software-guard-extensions) is a good place to start.

Documentation
-------------
- [Intel&reg; SGX for Linux\* OS](https://www.intel.com/content/www/us/en/developer/tools/software-guard-extensions/linux-overview.html) project home page on [Intel Developer Zone](https://www.intel.com/content/www/us/en/developer/overview.html)
- [Intel&reg; Confidential Computing Enabling documentation](https://cc-enabling.trustedservices.intel.com/)
- [Intel&reg; SGX for Linux\* OS — release documents](https://download.01.org/intel-sgx/latest/linux-latest/docs/)
  - [Developer Guide](https://download.01.org/intel-sgx/latest/linux-latest/docs/Intel_SGX_Developer_Guide_for_Linux.pdf) — enclave design patterns, sealing, attestation concepts
  - [Developer Reference](https://download.01.org/intel-sgx/latest/linux-latest/docs/Intel_SGX_Developer_Reference_for_Linux_OS.pdf) — SDK/EDL API reference (edger8r, trts/urts)
- Intel&reg; SGX Programming Reference[^sgx-progref]
  - [SDM Vol 3D: System Programming Guide, Part 4](https://www.intel.com/content/www/us/en/content-details/916745/intel-64-and-ia-32-architectures-software-developer-s-manual-volume-3d-system-programming-guide-part-4.html) — SGX architecture, data structures, ENCLS/ENCLU leaf function reference
  - [SDM Vol 2: Instruction Set Reference](https://www.intel.com/content/www/us/en/content-details/916605/intel-64-and-ia-32-architectures-software-developer-s-manual-combined-volumes-2a-2b-2c-and-2d-instruction-set-reference-a-z.html) — ENCLS/ENCLU instruction opcode encoding

[^sgx-progref]: The [original standalone doc (329298)](https://www.intel.com/content/dam/develop/external/us/en/documents/329298-002-629101.pdf) has been absorbed into the Intel&reg; Software Developer's Manual (SDM); the two SDM volumes above are the current authoritative references.

Downloads
---------
Pre-built packages and the SDK installer binary for Linux are published on [01.org](https://download.01.org/intel-sgx/latest/linux-latest/) as part of the [confidential-computing.sgx](https://github.com/intel/confidential-computing.sgx) release:
- [Intel&reg; SGX PSW and SDK](https://download.01.org/intel-sgx/latest/linux-latest/) — distro packages and the SDK installer binary
- [Intel&reg; SGX DCAP](https://download.01.org/intel-sgx/latest/dcap-latest/linux/) — quoting and verification libraries

For package repository setup, package-signing details, and Windows* distribution notes, see the consolidated repository's [Downloads](https://github.com/intel/confidential-computing.sgx#downloads) section.

Quick Start
-----------

Choose the path that matches your goal:

- **Build and install the SDK locally** — follow [Build the Intel&reg; SGX SDK](BUILDING.md#build-the-intel-sgx-sdk) and [Install the Intel&reg; SGX SDK](INSTALL.md#install-the-intel-sgx-sdk), then run the [sample code tests](INSTALL.md#test-the-intel-sgx-sdk-package-with-the-code-samples) or [hardware-mode samples](INSTALL.md#compile-and-run-the-code-samples-in-the-hardware-mode).
- **Bring up the full Intel&reg; SGX software stack** — if you also need the PSW, AESM, package repositories, or Docker-based flows, start from the consolidated repository's [Quick Start](https://github.com/intel/confidential-computing.sgx#quick-start).

### Containerized sample bring-up

For a single sample-enclave bring-up in Docker, this repository includes two containerized paths:

- **Build-and-run from source** — [build_infrastructure/docker/build/README.md](build_infrastructure/docker/build/README.md) builds the SDK installer and enclave runtime packages from this repository, then builds and runs `SampleEnclave` in a container.
- **Download-and-run from published packages** — [build_infrastructure/linux/installer/docker/README.md](build_infrastructure/linux/installer/docker/README.md) downloads a released SDK installer and installs the published `libsgx-urts` runtime package before building and running `SampleEnclave` in a container.

Supported Operating Systems
---------------------------
The following Linux\* distributions are supported for both building and installing the Intel&reg; SGX SDK and enclave runtime:

- Ubuntu\* Server (64-bit): 22.04, 24.04, 26.04 LTS
- Red Hat Enterprise Linux\* Server (64-bit): 9.6, 9.8, 10.0, 10.2
- CentOS\* Stream (64-bit): 9, 10
- SUSE Linux Enterprise Server\* (64-bit): 15 SP7, 16
- Anolis\* OS (64-bit): 8.10
- Azure\* Linux (64-bit): 3.0
- Debian\* (64-bit): 12, 13


Building
--------
<!-- Anchors kept for the sections moved to BUILDING.md, so existing deep links (e.g. from confidential-computing.sgx) still land here. -->
<a id="prerequisites"></a><a id="build-the-intel-sgx-sdk"></a><a id="build-the-intel-sgx-enclave-runtime-packages"></a><a id="offline-builds"></a><a id="compiler-warnings-as-errors"></a>

See [BUILDING.md](BUILDING.md) for the build prerequisites and for how to build the Intel&reg; SGX SDK installer and the enclave runtime packages, including offline builds and the build options.

Installation
------------
<!-- Anchors kept for the sections moved to INSTALL.md, so existing deep links (e.g. from confidential-computing.sgx) still land here. -->
<a id="install-the-intel-sgx-sdk"></a><a id="install-the-intel-sgx-enclave-runtime-packages"></a><a id="test-the-intel-sgx-sdk-package-with-the-code-samples"></a><a id="compile-and-run-the-code-samples-in-the-hardware-mode"></a>

See [INSTALL.md](INSTALL.md) for the runtime prerequisites, for how to install the Intel&reg; SGX SDK and the enclave runtime packages, and for how to verify the installation with the code samples in simulation and hardware mode.


Reproducibility
-----------------------------------------
Intel&reg; SGX SDK binaries are built inside a reproducible Docker container to allow independent verification. To reproduce the build environment and verify the binaries, follow the [reproducibility README](build_infrastructure/linux/reproducibility/README.md).

Most binaries can be compared against a locally rebuilt output using the standard `diff` command. A reproducibly built SDK is also a prerequisite for reproducing the Architectural Enclave (AE) binaries in the [consolidated repository](https://github.com/intel/confidential-computing.sgx) — see that project's [reproducibility README](https://github.com/intel/confidential-computing.sgx/blob/main/linux/reproducibility/README.md) and [AE reproducibility verifier](https://github.com/intel/confidential-computing.sgx/blob/main/linux/reproducibility/ae_reproducibility_verifier/README.md) for details.
