# ThreadExceptionStress

Concurrent C++ exception throw/catch across several TCS worker threads. Guards
the per-TCS exception-handling state — the regression test for the thread-safety
fix that restores SGX-native per-TCS storage.

Several host threads enter the same enclave and, each on its own TCS, run a tight
loop that throws and catches (with a nested throw and a rethrow of a different
type) tens of thousands of times, periodically crossing the enclave boundary via
an OCALL to interleave re-entries. A start latch holds the workers until `main`
opens it, but the overlap comes from the sheer number of rounds, not from a
synchronised start.

If that state is shared across TCSs instead of being per-thread, one thread's
unwind corrupts another's — surfacing either as a fatal signal or as a
caught-exception **miscount**, a handler catching the wrong type.

## Origin

Reported as
[`intel/confidential-computing.sgx.sdk#174`](https://github.com/intel/confidential-computing.sgx.sdk/issues/174)
— "Exception handling machinery no longer thread safe in SDK 2.29".

Build and run: see [`../README.md`](../README.md).
