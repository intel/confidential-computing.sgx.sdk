# EmergencyReuseExhaustion

More than 4 sequential throw/catch cycles on one TCS under OOM, each holding a
single emergency buffer and releasing it. Guards the emergency-buffer
**accounting**: without the `emergencyBuffersHeld` decrement in
`emergency_malloc_free()` the per-thread quota never recovers and the 5th throw
aborts.

## The bug it guards against

A buffer returns to the pool (see `EmergencyExceptionAlloc/` for the pool itself)
once its exception is fully handled, so throwing and catching **one at a time** —
never holding more than a single buffer — should work an unbounded number of
times. Before the fix it did not:

```c
if (info->emergencyBuffersHeld > 3) { return 0; }   // emergency_malloc: refuse the 5th
...
info->emergencyBuffersHeld++;                        // counted up on alloc
```

`emergency_malloc_free()` cleared the physical slot (`buffer_allocated[i] = false`)
but **never decremented the counter**, so it only ever climbed. After four throws
on a TCS — each fully caught and its buffer released — the 5th under OOM was
refused, `alloc_or_die()` called `std::terminate()`, and the enclave aborted. The
omission is still present in upstream libcxxrt and is unrelated to the SGX
spinlock changes.

## What the test does

One ECALL drains the enclave heap (deliberately small `HeapMaxSize`, ~1 MiB, so
exhaustion is cheap and independent of host RAM); a second runs **8 sequential
throw/catch cycles on one TCS** while it stays exhausted. Each cycle holds
exactly one buffer and frees it before the next, so the physical 16-slot pool is
never close to full — only the per-TCS held-count matters. A runtime missing the
decrement terminates on the 5th throw, which urts reports as
`SGX_ERROR_ENCLAVE_CRASHED` (or the process takes a fatal signal).

Because the abort comes purely from the missing decrement, this fails on **any**
SDK whose libcxxrt lacks the fix — including one built with
`-DLIBCXXRT_NO_EMERGENCY_MALLOC`, where the very first throw under OOM
terminates.

Build and run: see [`../README.md`](../README.md).
