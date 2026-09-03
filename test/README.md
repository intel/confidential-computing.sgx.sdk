# SDK functional tests (hardware-less subset)

Each test builds an enclave with the **installed** SDK and runs it end-to-end in
**simulation mode** (`SGX_MODE=SIM`) — no SGX hardware, no Docker. That is the
entry criterion for this tree, not the limit of the SDK's functional testing:
what lands here is what a stock CI runner can reproduce deterministically, which
is why the `functional-tests` job runs all of it on every push.

These validate the *shipped artifact*; the gtest unit tests (`make test`,
per-component `test/` dirs) compile the code under test straight out of the
working copy. A crash is a legitimate result here, so each test gets its own
process and its own timeout.

No BOM references this tree — nothing here ships in the installer or the distro
packages.

## Layout

One self-contained directory per test, `<TestName>/`, each with its own
`README.md` opening with what it guards and how it fails. The build recipe is
shared: `enclave-functest.mk` (derived from `SampleCode/SampleEnclave/Makefile`)
and `enclave-functest.lds`, so a test's own `Makefile` is a single `include`.

## Running locally

Self-contained: these reference only `$SGX_SDK`, never the SDK source tree, so
the directory runs just as well from a copy taken anywhere on disk. An installed
SDK is the only prerequisite.

```bash
source <sdk>/environment      # sets SGX_SDK; defaults to /opt/intel/sgxsdk
./run_tests.sh                # every test
```

Inside a repository checkout, `make functest` from the root does the same thing.

One test at a time:

```bash
cd ThreadExceptionStress                      # any <TestName>/; an example
make SGX_MODE=SIM
make SGX_MODE=SIM run                         # non-zero exit == test failed
```

Note that `make test` is a *different* suite — it runs the gtest unit tests in
each component's own `test/` directory and never touches this tree.

## Adding a new test

Tests are auto-discovered — `run_tests.sh` iterates over `test/*/Makefile`, so no
runner or workflow change is needed.

1. Copy the closest existing test — nothing in it names the test, so a plain
   copy needs no edits:

   ```bash
   cp -r test/ThreadExceptionStress test/MyNewTest
   cd test/MyNewTest && make clean
   ```

   ```
   App/main.cpp                 host side; its exit code is the verdict
   Enclave/enclave.cpp          trusted side
   Enclave/enclave.edl          ECALL/OCALL interface
   Enclave/enclave.config.xml   TCSNum, heap/stack size
   Makefile                     one line: include ../enclave-functest.mk
   README.md
   ```

   The shared `enclave-functest.mk` provides the `all` / `run` / `clean` targets.
   Set `App_Cpp_Files`, `Enclave_Cpp_Files` or `Enclave_Version_Script` before
   the include if a test needs more than the defaults.

2. Write the test. It must exit non-zero on failure and 0 on success, pass under
   `SGX_MODE=SIM`, finish within `RUN_TIMEOUT` (120 s), and be deterministic. If it
   uses N concurrent host threads, `<TCSNum>` must be at least N.
