# Building the Intel(R) Cryptography Primitives Library (CPL)

The ippcp library is built based on the Intel(R) Cryptography Primitives Library (CPL) open source project:
   * https://github.com/intel/cryptography-primitives
   * tag: [v2.3.0](https://github.com/intel/cryptography-primitives/tree/v2.3.0) (the commit the `ipp-crypto` submodule pins)

# Build Instructions

To build your own cryptographic library, complete the following steps:
1. Prepare the build environment.
   Read the Cryptography Primitives Library [BUILD.md](https://github.com/intel/cryptography-primitives/blob/v2.3.0/BUILD.md) for environment requirements and setup instructions.
   Among other requirements, the Cryptography Primitives Library depends on NASM version 2.16.02, which is not available in the package repositories of some Linux distributions.
2. Prepare the ipp-crypto source code.
   Run the following command in the root directory:
   ```bash
   make preparation
   ```
   This fetches the `ipp-crypto` submodule at its pinned commit and applies `0001-Cryptography-Primitives-for-SGX.patch` once (stamped in `ipp-crypto/.sgx_patched`). Running `make preparation` in this directory prepares only `ipp-crypto`. The build targets below run the same step when it is needed.
3. Build the ippcp library using the provided Makefile.
    1. Build with All-Loads-Mitigation
    ```bash
       $ make MITIGATION-CVE-2020-0551=LOAD
    ```
    2. Build with Branch-Mitigation
    ```bash
       $ make MITIGATION-CVE-2020-0551=CF
     ```
    3. Build with No Mitigation
    ```bash
       $ make
    ```
After a successful build, the static library `libippcp.a` and header files are copied to the appropriate directory.
Each mitigation mode builds in its own `ipp-crypto/build_<variant>` tree, so there is no need to run ```make clean``` before switching modes.
To build all three modes at once (in parallel with `-j`), run ```make ipp``` in the root directory; ```make ipp-load```, ```make ipp-cf``` and ```make ipp-default``` build a single mode.

# Reproducible Build

For a reproducible CPL build, follow the instructions in [reproducibility README.md](../../build_infrastructure/linux/reproducibility/README.md) to generate the CPL prebuilt.

Note when comparing against an older prebuilt: the build tree layout changed from a single shared `ipp-crypto/build/` to the per-variant `ipp-crypto/build_<variant>/`. nasm records the absolute path of each assembly source in an `STT_FILE` symbol, so libraries built with the two layouts differ in those path strings (and in the archive symbol-table offsets that shift with them), while all code, relocations and section contents are identical.

# Generating SGX Dispatcher Code

After building the library, generate the SGX dispatcher code:
```bash
$ make disp
```
The ```disp``` target in the Makefile executes the following steps:
1. Enter the IPP Custom Library Tool directory
```bash
$ cd ./ipp-crypto/tools/ipp_custom_library_tool_python
```
2. Generate a function list from the header file ippcp.h:
```bash
$ awk -F\, '/IPPAPI\(/ {print $2}' ../../../inc/ippcp.h | awk '{print $1}' > functions.txt
```
3. Generate the dispatcher code using the Custom Library Tool
```bash
$ python3 clt.py -g -p ./ -ff functions.txt -arch intel64 -d sse42 avx2 avx512ifma -root ../../install_no_mitigation --prefix sgx_disp_
```
4. Verify that the dispatcher code was generated successfully
```bash
$ ./build_custom_library_intel64.sh
```
5. Copy the generated dispatcher source files to the SDK directory
```bash
$ cp custom_dispatcher/intel64/*.c ../../../../../sdk/tlibcrypto/ipp/ipp_disp/intel64/
```
