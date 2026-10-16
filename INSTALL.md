Installing the Intel&reg; SGX SDK for Linux\* OS
================================================

This document describes how to install the Intel&reg; SGX SDK and the enclave runtime packages, and how to verify the installation with the code samples. See [BUILDING.md](BUILDING.md) for how to build them from source, and [README.md](README.md) for an overview of the repository.
To install prebuilt packages instead, see [Downloads](README.md#downloads); for other setups, see [Quick Start](README.md#quick-start).

> [!TIP]
> For the full Intel&reg; SGX stack (PSW, DCAP, package repositories), see the [Intel&reg; SGX Software Installation Guide for Linux\* OS](https://cc-enabling.trustedservices.intel.com/intel-sgx-sw-installation-guide-linux/01/introduction/).

Before installing, ensure that:

- Your system runs one of the [supported operating systems](README.md#supported-operating-systems).
- Install the runtime prerequisites for your distribution:
  * On Debian 12 and Debian 13:
    ```bash
    sudo apt-get install build-essential python3
    sudo update-alternatives --install /usr/bin/python python /usr/bin/python3 1
    ```
  * On Ubuntu 22.04, Ubuntu 24.04, and Ubuntu 26.04:
    ```bash
    sudo apt-get install build-essential python-is-python3
    ```
  * On Red Hat Enterprise Linux 9 and 10:
    ```bash
    sudo yum groupinstall 'Development Tools'
    sudo yum install python3
    ```
  * On CentOS Stream 9 and 10, and Azure Linux 3.0:
    ```bash
    sudo dnf group install 'Development Tools'
    sudo dnf install python3
    ```
  * On Anolis OS 8.10:
    ```bash
    sudo dnf group install 'Development Tools'
    sudo dnf install python3
    sudo alternatives --set python /usr/bin/python3
    ```
  * On SUSE Linux Enterprise Server 15 SP7 and 16:
    ```bash
    sudo zypper install --type pattern devel_basis
    sudo zypper install python3
    sudo update-alternatives --install /usr/bin/python python /usr/bin/python3 1
    ```

## Install the Intel&reg; SGX SDK
The `make sdk_install_pkg` build produces the installer at `build_infrastructure/linux/installer/bin/sgx_linux_x64_sdk_${version}.bin`. Install it as follows (the installer will prompt you to accept the license; adjust `--prefix` to your preferred location):
```bash
cd build_infrastructure/linux/installer/bin
./sgx_linux_x64_sdk_${version}.bin --prefix {SDK_INSTALL_PATH_PREFIX}
```

> [!NOTE]
> Set up the environment variables before compiling your code:
> ```bash
> source ${sgx-sdk-install-path}/environment
> ```

## Install the Intel&reg; SGX Enclave Runtime Packages
This repository also builds the SGX enclave runtime library packages ([`libsgx-urts`](enclave_runtime/urts), [`libsgx-enclave-common`](enclave_runtime/enclave_common)) and the accompanying development headers package ([`libsgx-headers`](build_infrastructure/linux/installer/common/libsgx-headers/BOMs/libsgx-headers.txt)).

For package repository setup, distro-specific install commands, upgrade guidance, and optional DCAP/AESM components, follow the consolidated repository's [Install the Intel&reg; SGX PSW](https://github.com/intel/confidential-computing.sgx#install-the-intel-sgx-psw)[^runtime-vs-psw] section. If you are bringing up remote attestation, use that guide together with the [DCAP samples](README.md#dcap-samples) linked in the README.

[^runtime-vs-psw]: In the [consolidated repository](https://github.com/intel/confidential-computing.sgx), the runtime shared libraries (`libsgx_urts.so`, `libsgx_enclave_common.so`) are packaged with the Intel&reg; SGX Platform Software (PSW); here they are built directly from `enclave_runtime/`.

## Test the Intel&reg; SGX SDK Package with the Code Samples
- Compile and run each code sample in Simulation mode to verify the package:
  ```bash
  cd ${sgx-sdk-install-path}/SampleCode/LocalAttestation
  make SGX_MODE=SIM
  cd bin && ./app
  ```
  Use similar commands for other code samples.

## Compile and Run the Code Samples in the Hardware Mode
If you use an Intel SGX hardware enabled machine, you can run the code samples in hardware mode.
Ensure that your machine is running a Linux\* kernel with SGX driver support[^in-kernel-driver-info-note] and that the Intel&reg; SGX PSW is installed.
See the [confidential-computing.sgx](https://github.com/intel/confidential-computing.sgx) project for how to build and install the Intel&reg; SGX PSW.

[^in-kernel-driver-info-note]: The Linux\* kernel contains the necessary driver since the mainline kernel release `5.11`.

- Compile and run each code sample in hardware mode (debug build):
  ```bash
  cd ${sgx-sdk-install-path}/SampleCode/LocalAttestation
  make
  cd bin && ./app
  ```
  Use similar commands for other code samples.

  > ℹ️ **Note:** On Ubuntu 22.04 or any distro with systemd v248 or later, `/dev/sgx_enclave` is only accessible by users in the `sgx` group. Run the enclave application as a user in that group:
  > ```bash
  > # check systemd version:
  > systemctl --version
  > # add the sgx group to the user if v248 or above:
  > sudo usermod -a -G sgx <username>
  > ```
